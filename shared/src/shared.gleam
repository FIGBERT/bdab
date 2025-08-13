import envoy
import gleam/int
import gleam/option.{type Option}
import gleam/string

pub type Book {
  Book(desc: String, source: String, prev: Int, next: Int)
}

fn server_url() -> String {
  case envoy.get("PROD") {
    Ok(val) if val != "" -> "/"
    Ok(_) | Error(_) -> "http://localhost:4000/"
  }
}

pub fn api_route(path: List(String), index: Option(Int)) -> String {
  let suffix =
    index
    |> option.map(int.to_string)
    |> option.map(fn(idx) { "/" <> idx })
    |> option.unwrap("")
  server_url() <> "api/" <> string.join(path, "/") <> suffix
}

pub fn static_route(path: List(String)) -> String {
  server_url() <> "static/" <> string.join(path, "/")
}

pub fn client_url(path: List(String)) -> String {
  let suffix = string.join(path, "/")
  case envoy.get("PROD") {
    Ok(val) if val != "" -> "/" <> suffix
    Ok(_) | Error(_) -> "http://localhost:1234/" <> suffix
  }
}
