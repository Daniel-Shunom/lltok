import bpe
import gleam/int
import gleam/io
import gleam/list
import printer
import simplifile
import tok

pub fn main() -> Nil {
  let assert Ok(text) = simplifile.read("DECL.txt")
  let in_toks = tok.clean_input(text)
  let tlt = bpe.new_tlt()

  let data = bpe.bpe_encode_percent(in_toks, list.length(in_toks), tlt, 0.05)

  io.println("Before reduction: " <> int.to_string(list.length(in_toks)))
  io.println(
    "After reduction : " <> int.to_string(list.length(data.compresses_list)),
  )

  printer.bpedata_to_str(data)
  |> io.println()

}
