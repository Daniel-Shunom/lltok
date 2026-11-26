#!/usr/bin/env escript
%%! +S 1
-mode(compile).

%% Invoke the compiled Gleam decoder directly, without application printing.
main([]) ->
    Root = filename:dirname(filename:dirname(filename:absname(escript:script_name()))),
    run(Root, filename:join(Root, "DECL.txt"), 0.05);
main([Input]) -> main([Input, "0.05"]);
main([Input, TargetString]) ->
    Root = filename:dirname(filename:dirname(filename:absname(escript:script_name()))),
    Target = list_to_float(TargetString),
    true = Target >= 0.0 andalso Target =< 1.0,
    run(Root, filename:absname(Input), Target).

run(Root, Input, Target) ->
    Paths = filelib:wildcard(filename:join([Root, "build", "dev", "erlang", "*", "ebin"])),
    ok = code:add_paths(Paths),
    {ok, Text} = file:read_file(Input),
    Initial = tok:clean_input(Text),
    %% Training and verification are deliberately outside every decode timer.
    io:format("Training on ~B bytes; target fraction remaining: ~p~n", [byte_size(Text), Target]),
    {TrainUs, {b_p_e_data, _, Lookup, Tokens, Fraction}} = timer:tc(fun() ->
        bpe:bpe_encode_percent(Initial, length(Initial), bpe:new_tlt(), Target)
    end),
    io:format("Training: ~.3f seconds | fraction remaining: ~.4f~n", [TrainUs / 1000000, Fraction]),
    {token_lookup_table, Merges} = Lookup,
    io:format("Learned lookup entries: ~B~n", [map_size(Merges)]),
    Text = decoder:decode(Tokens),
    _ = decode_many(20, Tokens, 0),
    Iterations = calibrate(Tokens, 1),
    Samples = [sample(Tokens, Iterations) || _ <- lists:seq(1, 7)],
    Sorted = lists:sort(Samples),
    Median = lists:nth(4, Sorted),
    Bytes = byte_size(Text),
    Count = length(Tokens),
    io:format("Decoder benchmark (warm, single Erlang scheduler)~n"),
    io:format("OTP: ~s | OS: ~p~n", [erlang:system_info(otp_release), os:type()]),
    io:format("Input: ~B UTF-8 bytes | ~B encoded tokens~n", [Bytes, Count]),
    io:format("Round-trip: exact~n"),
    io:format("Iterations per batch: ~B | batches: 7~n", [Iterations]),
    io:format("Microseconds per decode, each batch: ~p~n", [Samples]),
    io:format("Median: ~.2f us (~.3f ms) per document~n", [Median, Median / 1000]),
    io:format("Throughput: ~.2f MB/s | ~B tokens/s~n", [
        Bytes / Median, round(Count * 1000000 / Median)
    ]),
    io:format("Range: ~.2f to ~.2f us per document~n", [hd(Sorted), lists:last(Sorted)]).

calibrate(Tokens, Iterations) ->
    {Elapsed, _} = timer:tc(fun() -> decode_many(Iterations, Tokens, 0) end),
    case Elapsed >= 200000 orelse Iterations >= 1048576 of
        true -> Iterations;
        false -> calibrate(Tokens, Iterations * 2)
    end.

sample(Tokens, Iterations) ->
    {Elapsed, Checksum} = timer:tc(fun() -> decode_many(Iterations, Tokens, 0) end),
    true = Checksum > 0,
    Elapsed / Iterations.

decode_many(0, _, TotalBytes) -> TotalBytes;
decode_many(N, Tokens, TotalBytes) ->
    Decoded = decoder:decode(Tokens),
    decode_many(N - 1, Tokens, TotalBytes + byte_size(Decoded)).
