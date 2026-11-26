import bpe
import decoder
import gleam/list
import tok

pub fn empty_and_unmerged_tokens_test() {
  assert decoder.decode([]) == ""
  let text = "  hello\tworld\r\n\nend  "
  assert decoder.decode(tok.clean_input(text)) == text
}

pub fn merged_tokens_round_trip_test() {
  let text = "cat  dog\tcat\r\n café 👩‍💻 é"
  let tokens = tok.clean_input(text)
  let fully_merged =
    bpe.bpe_encode_percent(tokens, list.length(tokens), bpe.new_tlt(), 0.0)
  assert decoder.decode(fully_merged.compresses_list) == text
  let partially_merged =
    bpe.bpe_encode_percent(tokens, list.length(tokens), bpe.new_tlt(), 0.95)
  assert decoder.decode(partially_merged.compresses_list) == text
}

pub fn literal_markers_and_escapes_survive_test() {
  let text = "</w> cat</w>fish </w></w> \\n \\t\n"
  let tokens = tok.clean_input(text)
  assert decoder.decode(tokens) == text
  let data =
    bpe.bpe_encode_percent(tokens, list.length(tokens), bpe.new_tlt(), 0.0)
  assert decoder.decode(data.compresses_list) == text
}

pub fn whitespace_only_round_trip_test() {
  let text = " \t\r\n\n  "
  let tokens = tok.clean_input(text)
  let data =
    bpe.bpe_encode_percent(tokens, list.length(tokens), bpe.new_tlt(), 0.0)
  assert decoder.decode(data.compresses_list) == text
}
