//// Top level BPE implementation.

import gleam/bool
import gleam/dict
import gleam/int
import gleam/list
import gleam/result
import tok

pub type BPEData {
  BPEData(
    tpt: TokenPairTable,
    tlt: TokenLookupTable,
    compresses_list: List(tok.Token),
    final_pct_compression: Float,
  )
}

pub type TokenPair {
  TokenPair(t1: tok.Token, t2: tok.Token)
}

pub type TokenPairTable {
  TokenPairTable(table: dict.Dict(TokenPair, Int))
}

pub type TokenLookupTable {
  TokenLookupTable(table: dict.Dict(tok.Token, TokenPair))
}

pub fn new_tpt() {
  TokenPairTable(dict.new())
}

pub fn new_tlt() {
  TokenLookupTable(dict.new())
}

pub fn bpe_encode_percent(
  toks: List(tok.Token),
  base_len: Int,
  tlt: TokenLookupTable,
  target: Float,
) {
  encode_loop(toks, list.length(toks), base_len, tlt, target)
}

fn encode_loop(
  toks: List(tok.Token),
  current_length: Int,
  base_len: Int,
  tlt: TokenLookupTable,
  target: Float,
) {
  let new_tpt =
    new_tpt()
    |> scan_into_tpt(toks)

  case get_most_common_token_pair(new_tpt) {
    Error(Nil) -> {
      let fpc = int.to_float(current_length) /. int.to_float(base_len)
      BPEData(new_tpt, tlt, toks, fpc)
    }

    Ok(pr) -> {
      let replacement = tok.merge(pr.t1, pr.t2)

      let new_tlt =
        dict.insert(tlt.table, replacement, pr)
        |> TokenLookupTable()

      let #(new_in_toks, replacements) = replace_pair(pr, toks, replacement)
      let new_length = current_length - replacements

      let compression_size = int.to_float(new_length) /. int.to_float(base_len)

      case compression_size <=. target {
        True -> {
          BPEData(new_tpt, new_tlt, new_in_toks, compression_size)
        }

        False -> {
          encode_loop(new_in_toks, new_length, base_len, new_tlt, target)
        }
      }
    }
  }
}

pub fn replace_pair(
  pair: TokenPair,
  input: List(tok.Token),
  with: tok.Token,
) -> #(List(tok.Token), Int) {
  let #(reversed, replacements) = replace_pair_helper(input, pair, with, [], 0)
  #(list.reverse(reversed), replacements)
}

fn replace_pair_helper(
  input: List(tok.Token),
  target: TokenPair,
  sub_with: tok.Token,
  acc: List(tok.Token),
  replacements: Int,
) {
  case input {
    [] -> #(acc, replacements)
    [last] -> #([last, ..acc], replacements)
    [first, second, ..rest] -> {
      case TokenPair(first, second) == target {
        True -> {
          replace_pair_helper(
            rest,
            target,
            sub_with,
            [sub_with, ..acc],
            replacements + 1,
          )
        }

        False -> {
          replace_pair_helper(
            [second, ..rest],
            target,
            sub_with,
            [first, ..acc],
            replacements,
          )
        }
      }
    }
  }
}

pub fn scan_into_tpt(
  tpt: TokenPairTable,
  toks: List(tok.Token),
) -> TokenPairTable {
  case toks {
    [first, second, ..rest] -> {
      let remaining = [second, ..rest]
      use <- bool.lazy_guard(
        first.ends_word || first.whitespace || second.whitespace,
        fn() { scan_into_tpt(tpt, remaining) },
      )

      let pair = TokenPair(first, second)
      let count = case dict.get(tpt.table, pair) {
        Ok(count) -> count
        Error(_) -> 0
      }

      dict.insert(tpt.table, pair, count + 1)
      |> TokenPairTable()
      |> scan_into_tpt(remaining)
    }
    _ -> tpt
  }
}

pub fn scan_into_tlt(
  tpt: TokenPairTable,
  tlt: TokenLookupTable,
  with_tok: tok.Token,
  // typically the substituent token
) -> TokenLookupTable {
  let mft = get_most_common_token_pair(tpt)
  case mft {
    Error(Nil) -> tlt
    Ok(tp) -> {
      dict.insert(tlt.table, with_tok, tp)
      |> TokenLookupTable()
    }
  }
}

fn get_most_common_token_pair(tpt: TokenPairTable) {
  dict.to_list(tpt.table)
  |> list.reduce(fn(t1, t2) {
    let #(_, t1_count) = t1
    let #(_, t2_count) = t2
    case t1_count > t2_count {
      True -> t1
      False -> t2
    }
  })
  |> result.map(fn(t) {
    let #(tp, _) = t
    tp
  })
}
