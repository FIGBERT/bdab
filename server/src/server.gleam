import glaml.{type Document, type Node}
import gleam/dict.{type Dict}
import gleam/erlang/process
import gleam/int
import gleam/list
import gleam/result
import gleam/string
import mist
import shared.{type Book}
import wisp.{type Request, type Response}
import wisp/wisp_mist

type Err {
  TooMuchYAML
  TooLittleYAML
  BenjiBorkedTheParsingOfYAML
  PoorlyFormattedYAML
  ParseErrorYAML
}

type Context {
  Context(store: Dict(Int, Book))
}

fn parse(in: List(Document)) -> Result(Dict(Int, Book), Err) {
  let root_to_list = fn(node: Node) -> Result(List(Node), Err) {
    case node {
      glaml.NodeSeq(list) -> Ok(list)
      _ -> Error(PoorlyFormattedYAML)
    }
  }
  let get_param = fn(node: Node, selector: String) -> Result(String, Err) {
    case glaml.select_sugar(from: node, selector:) {
      Ok(glaml.NodeStr(str)) -> Ok(str)
      _ -> Error(PoorlyFormattedYAML)
    }
  }
  let node_to_book = fn(node: Node) -> Result(Book, Err) {
    let title = get_param(node, "title")
    let desc = get_param(node, "description")
    let source = get_param(node, "source")

    case title, desc, source {
      Ok(title), Ok(desc), Ok(source) ->
        Ok(shared.Book(title:, desc:, source:, id: 0))
      _, _, _ -> Error(PoorlyFormattedYAML)
    }
  }
  let list_to_books = fn(l: List(Node)) -> Result(Dict(Int, Book), Err) {
    list.map(l, node_to_book)
    |> result.all
    |> result.map(list.index_map(_, fn(x, i) { #(i, x) }))
    |> result.map(dict.from_list)
  }

  case in {
    [doc] -> {
      doc
      |> glaml.document_root
      |> glaml.select_sugar("books")
      |> result.map_error(fn(_) { BenjiBorkedTheParsingOfYAML })
      |> result.try(root_to_list)
      |> result.try(list_to_books)
    }
    [_, ..] -> Error(TooMuchYAML)
    [] -> Error(TooLittleYAML)
  }
}

fn middleware(req: Request, handle_request: fn(Request) -> Response) -> Response {
  let req = wisp.method_override(req)
  use <- wisp.log_request(req)
  use <- wisp.rescue_crashes
  use req <- wisp.handle_head(req)
  //use req <- wisp.csrf_known_header_protection(req)
  handle_request(req)
}

fn handle_request(req: Request, ctx: Context) -> Response {
  use req <- middleware(req)
  case wisp.path_segments(req) {
    ["random"] -> random(req, ctx)
    ["book", id] -> {
      case int.parse(id) {
        Ok(id) -> book(req, ctx, id)
        Error(_) -> error(req, ctx)
      }
    }
    _ -> wisp.not_found()
  }
}

fn random(_req: Request, ctx: Context) -> Response {
  int.random(dict.size(ctx.store))
  |> int.to_string
  |> string.append("/book/", _)
  |> wisp.redirect
  |> wisp.set_header("Access-Control-Allow-Origin", "*")
}

fn index(id: Int, size: Int, callback: fn(Int) -> Response) -> Response {
  case id {
    _ if id < 0 ->
      wisp.redirect("/book/" <> int.to_string(size - 1))
      |> wisp.set_header("Access-Control-Allow-Origin", "*")
    _ if id >= size ->
      wisp.redirect("/book/0")
      |> wisp.set_header("Access-Control-Allow-Origin", "*")
    _ -> callback(id)
  }
}

fn book(_req: request, ctx: Context, id: Int) -> Response {
  use idx <- index(id, dict.size(ctx.store))
  case dict.get(ctx.store, idx) {
    Ok(bk) -> {
      wisp.response(200)
      |> wisp.set_header("content-type", "text/plain; charset=utf-8")
      |> wisp.set_header("Access-Control-Allow-Origin", "*")
      |> wisp.string_body(string.join(
        [
          int.to_string(id),
          bk.title,
          bk.desc,
          bk.source,
          int.to_string(bk.id),
        ],
        with: "\n",
      ))
    }
    Error(_) -> wisp.response(404)
  }
}

fn error(_req: request, _ctx: Context) -> Response {
  wisp.response(400)
}

pub fn main() -> Nil {
  let data =
    "books.yaml"
    |> glaml.parse_file
    |> result.map_error(fn(_) { ParseErrorYAML })
    |> result.map(parse)
    |> result.flatten

  case data {
    Ok(store) -> {
      let assert Ok(_) =
        handle_request(_, Context(store:))
        |> wisp_mist.handler("")
        |> mist.new
        |> mist.start
      process.sleep_forever()
    }
    Error(_) -> Nil
  }
}
