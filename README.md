# lltok

A small word-based BPE trainer and decoder written in Gleam.
It preserves whitespace and keeps merges within words.

On `main`, `gleam run` runs the `DECL.txt` demo using the Gleam trainer and
decoder. Only the standard Gleam/Erlang toolchain is needed to run it.

Run the example or tests:

```powershell
gleam run
gleam test
```

## Reddit benchmark

Fetch a small cached sample, train on it, and measure decoding:

```powershell
$sample = python benchmark/fetch_dataset.py
gleam build
escript benchmark/decode.escript $sample 0.05
```

The last argument is the fraction of initial tokens to retain: `0.5` targets
50% remaining; `0.05` targets 5%. Training stops earlier if no merges remain.
These are token-count ratios, not compressed file sizes.

See [benchmark/README.md](benchmark/README.md) for sample options and timing details.
