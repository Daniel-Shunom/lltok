import bpe
import gleam/dict
import gleam/int
import gleam/list
import gleam/string
import gleeunit
import printer
import tok

pub fn main() -> Nil {
  gleeunit.main()
}

// gleeunit test functions end in `_test`
pub fn hello_world_test() {
  let name = "Joe"
  let greeting = "Hello, " <> name <> "!"

  assert greeting == "Hello, Joe!"
}

pub fn whitespace_is_preserved_test() {
  let text = "  hello\tworld\r\nnext\n  "
  let tokens = tok.clean_input(text)
  let restored =
    tokens
    |> list.filter(fn(token) { token != tok.eow_tok })
    |> list.map(fn(token) {
      let value = token.text
      value
    })
    |> string.join("")
  assert restored == text
  assert tok.clean_input("") == []
}

pub fn merges_preserve_whitespace_and_word_boundaries_test() {
  let text = "cat  dog\tcat\r\n"
  let tokens = tok.clean_input(text)
  let data =
    bpe.bpe_encode_percent(tokens, list.length(tokens), bpe.new_tlt(), 0.0)
  let restored =
    data.compresses_list
    |> list.map(fn(token) {
      let value = token.text
      value
    })
    |> string.join("")
    |> string.replace("</w>", "")
  assert restored == text
  assert dict.size(data.tpt.table) == 0
  assert list.contains(data.compresses_list, tok.make_token("cat</w>"))
}

pub fn printers_abbreviate_large_outputs_test() {
  let tokens =
    int.range(0, 25, [], fn(acc, i) { [i, ..acc] })
    |> list.reverse()
    |> list.map(fn(i) { tok.make_token("item-" <> int.to_string(i)) })
  let output = printer.tokens_to_str(tokens)
  assert string.contains(output, "5 rows omitted")
  assert string.contains(output, "Tok(item-0)")
  assert string.contains(output, "Tok(item-24)")
  assert !string.contains(output, "Tok(item-10)")
  assert !string.contains(
    printer.tokens_to_str(list.take(tokens, 20)),
    "omitted",
  )

  let pairs =
    list.map(tokens, fn(token) {
      #(bpe.TokenPair(token, tok.make_token("x")), 1)
    })
  let table_output =
    printer.tpt_to_str(bpe.TokenPairTable(dict.from_list(pairs)))
  assert string.contains(table_output, "5 rows omitted")
  assert list.length(string.split(table_output, " -- ")) == 21
}

pub fn whitespace_escapes_are_display_only_test() {
  let output =
    printer.tokens_to_str([tok.make_token("\t\n\r "), tok.make_token("\\n")])
  assert string.contains(output, "Tok(\\t\\n\\r\\u{20})")
  assert string.contains(output, "Tok(\\\\n)")
}

pub fn replacement_count_handles_overlaps_and_mismatches_test() {
  let a = tok.make_token("a")
  let b = tok.make_token("b")
  let c = tok.make_token("c")
  let aa = tok.merge(a, a)
  assert bpe.replace_pair(bpe.TokenPair(a, a), [a, a, a, a, a], aa)
    == #([aa, aa, a], 2)

  let bc = tok.merge(b, c)
  assert bpe.replace_pair(bpe.TokenPair(b, c), [a, b, c], bc) == #([a, bc], 1)
  assert bpe.replace_pair(bpe.TokenPair(b, c), [a], bc) == #([a], 0)
  assert bpe.replace_pair(bpe.TokenPair(b, c), [], bc) == #([], 0)
}

pub fn pair_scan_counts_overlaps_and_respects_boundaries_test() {
  let a = tok.make_token("a")
  let tokens = [a, a, a, tok.eow_tok, tok.make_token(" "), a]
  let table = bpe.scan_into_tpt(bpe.new_tpt(), tokens)
  assert dict.get(table.table, bpe.TokenPair(a, a)) == Ok(2)
  assert dict.get(table.table, bpe.TokenPair(a, tok.eow_tok)) == Ok(1)
  assert dict.size(table.table) == 2
}

pub fn merged_tokens_inherit_boundary_flags_test() {
  let c = tok.make_token("c")
  let at = tok.make_token("at")
  let cat = tok.merge(c, at)
  assert cat.text == "cat"
  assert !cat.whitespace
  assert !cat.ends_word
  assert tok.merge(cat, tok.eow_tok) == tok.make_token("cat</w>")
  assert tok.make_token("\r\n").whitespace
  assert !tok.make_token("").whitespace
}
