import bpe
import gleam/dict
import gleam/float
import gleam/int
import gleam/list
import gleam/order
import gleam/string
import tok

pub fn bpedata_to_str(bped: bpe.BPEData) {
  let pct_str =
    "Final Percent compression: "
    <> float.to_string(bped.final_pct_compression *. 100.0)
    <> "%\n"
  let tpt = tpt_to_str(bped.tpt)
  let tlt = tlt_to_str(bped.tlt)
  let toks = tokens_to_str(bped.compresses_list)
  pct_str <> tpt <> tlt <> toks
}

pub fn tpt_to_str(tpt: bpe.TokenPairTable) {
  dict.to_list(tpt.table)
  |> list.sort(fn(tp1, tp2) {
    int.compare(tp1.1, tp2.1)
    |> order.negate()
  })
  |> list.map(fn(entry) {
    let #(bpe.TokenPair(a, b), count) = entry
    #(format_token(a), format_token(b), int.to_string(count))
  })
  |> format_table("TokenPairTable", " -- ", "    --->    ", _)
}

pub fn tlt_to_str(tlt: bpe.TokenLookupTable) {
  dict.to_list(tlt.table)
  |> list.map(fn(entry) {
    let #(replacement, bpe.TokenPair(a, b)) = entry
    #(format_token(replacement), format_token(a), format_token(b))
  })
  |> format_table("TokenLookupTable", "    --->    ", " -- ", _)
}

pub fn tokens_to_str(tokens: List(tok.Token)) -> String {
  let entries = list.map(tokens, fn(token) { "    " <> format_token(token) })
  case entries {
    [] -> "[]"
    _ -> "[\n" <> string.join(summarize(entries), ",\n") <> "\n]"
  }
}

fn summarize(rows: List(String)) -> List(String) {
  let count = list.length(rows)
  case count > 20 {
    False -> rows
    True ->
      list.append(list.take(rows, 10), [
        "        ... (" <> int.to_string(count - 20) <> " rows omitted) ...",
        ..list.drop(rows, count - 10)
      ])
  }
}

fn format_token(token: tok.Token) -> String {
  let value = token.text
  // ASCII escapes keep control, combining, and wide characters from moving columns.
  let escaped =
    value
    |> string.to_utf_codepoints()
    |> list.map(fn(codepoint) {
      let code = string.utf_codepoint_to_int(codepoint)
      case code {
        9 -> "\\t"
        10 -> "\\n"
        13 -> "\\r"
        32 -> "\\u{20}"
        34 -> "\\\""
        92 -> "\\\\"
        _ if code >= 33 && code <= 126 -> string.from_utf_codepoints([codepoint])
        _ -> {
          let assert Ok(hex) = int.to_base_string(code, 16)
          "\\u{" <> hex <> "}"
        }
      }
    })
    |> string.join("")
  "Tok(" <> escaped <> ")"
}

fn format_table(
  title: String,
  first_separator: String,
  second_separator: String,
  rows: List(#(String, String, String)),
) -> String {
  let widths =
    list.fold(rows, #(0, 0, 0), fn(widths, row) {
      #(
        int.min(24, int.max(widths.0, string.length(row.0))),
        int.min(24, int.max(widths.1, string.length(row.1))),
        int.min(24, int.max(widths.2, string.length(row.2))),
      )
    })

  let lines =
    list.map(rows, fn(row) {
      format_row(row, widths, first_separator, second_separator)
    })

  title <> "\n" <> string.join(summarize(lines), "\n") <> "\n"
}

fn format_row(
  row: #(String, String, String),
  widths: #(Int, Int, Int),
  first_separator: String,
  second_separator: String,
) -> String {
  let line =
    "        "
    <> string.pad_end(string.slice(row.0, 0, widths.0), widths.0, " ")
    <> first_separator
    <> string.pad_end(string.slice(row.1, 0, widths.1), widths.1, " ")
    <> second_separator
    <> string.slice(row.2, 0, widths.2)

  let remaining = #(
    string.slice(row.0, widths.0, string.length(row.0)),
    string.slice(row.1, widths.1, string.length(row.1)),
    string.slice(row.2, widths.2, string.length(row.2)),
  )
  case remaining {
    #("", "", "") -> line
    _ ->
      line
      <> "\n"
      <> format_row(
        remaining,
        widths,
        string.pad_end("", string.length(first_separator), " "),
        string.pad_end("", string.length(second_separator), " "),
      )
  }
}
