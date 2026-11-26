import gleam/list
import gleam/string
import tok

pub fn decode(tokens: List(tok.Token)) -> String {
  tokens
  |> list.map(fn(token) {
    case token.ends_word {
      True -> string.drop_end(token.text, string.length(tok.eow_tok.text))
      False -> token.text
    }
  })
  |> string.join("")
}
