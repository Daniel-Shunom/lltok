import gleam/list
import gleam/string

pub fn clean_input(input) {
  tokenize(string.to_graphemes(input), False, [])
  |> list.reverse()
}

fn tokenize(chars, in_word, acc) {
  case chars {
    [] ->
      case in_word {
        True -> [eow_tok, ..acc]
        False -> acc
      }
    [char, ..rest] -> {
      let token = make_token(char)
      case is_whitespace(token), in_word {
        True, True -> tokenize(rest, False, [token, eow_tok, ..acc])
        True, False -> tokenize(rest, False, [token, ..acc])
        False, _ -> tokenize(rest, True, [token, ..acc])
      }
    }
  }
}

pub fn to_tokens(words) {
  list.map(words, fn(word) { make_token(word) })
}

pub fn make_token(text: String) -> Token {
  Token(
    text: text,
    whitespace: text != "" && string.trim(text) == "",
    ends_word: string.ends_with(text, eow_tok.text),
  )
}

pub fn merge(left: Token, right: Token) -> Token {
  Token(
    text: left.text <> right.text,
    whitespace: False,
    ends_word: right.ends_word,
  )
}

pub fn eot_has_eow(token: Token) -> Bool {
  token.ends_word
}

pub fn is_whitespace(token: Token) -> Bool {
  token.whitespace
}

pub type Token {
  Token(text: String, whitespace: Bool, ends_word: Bool)
}

pub const eow_tok = Token(text: "</w>", whitespace: False, ends_word: True)
