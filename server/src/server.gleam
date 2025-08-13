import envoy
import gleam/dict.{type Dict}
import gleam/http
import gleam/int
import gleam/javascript/array.{type Array}
import gleam/javascript/promise.{type Promise}
import gleam/list
import gleam/result
import gleam/string
import glen.{type Request, type Response}
import lustre/attribute as att
import lustre/element
import lustre/element/html
import shared.{type Book}

pub type Metadata {
  Metadata(isbn: String, title: String, source: String, link: String)
}

pub type StripeProduct {
  StripeProduct(
    id: String,
    description: String,
    price_id: String,
    metadata: Metadata,
  )
}

type Context {
  Context(store: Dict(Int, StripeProduct))
}

@external(javascript, "./stripe.mjs", "products")
fn products() -> Promise(Array(StripeProduct))

@external(javascript, "./stripe.mjs", "checkout")
fn checkout(
  id: String,
  success: String,
  cancel: String,
  error: string,
) -> Promise(String)

fn handle_request(req: Request, ctx: Context) -> Promise(Response) {
  use <- glen.log(req)
  use <- glen.rescue_crashes
  use <- glen.static(req, "/static", "static")

  case glen.path_segments(req) {
    ["api", "random"] -> random(req, ctx)
    ["api", "book", id] -> {
      case int.parse(id) {
        Ok(id) -> book(req, ctx, id)
        Error(_) -> error("Index not a number.")
      }
    }
    ["api", "stripe", id] -> {
      case int.parse(id) {
        Ok(id) -> stripe(req, ctx, id)
        Error(_) -> error("Index not a number.")
      }
    }
    _ -> index(req)
  }
}

fn index(req: Request) -> Promise(Response) {
  use <- glen.require_method(req, http.Get)
  let template =
    html.html([att.lang("en")], [
      html.head([], [
        html.meta([att.charset("UTF-8")]),
        html.meta([
          att.name("viewport"),
          att.content("width=device-width, initial-scale=1.0"),
        ]),
        html.title([], "Blind Date A Book"),
        html.meta([
          att.name("description"),
          att.content(
            "Find your next read in this curated selection of books with only a description to guide you.",
          ),
        ]),
        html.script(
          [att.type_("module"), att.src("/static/client.min.mjs")],
          "",
        ),
      ]),
      html.body([], []),
    ])

  template
  |> element.to_document_string
  |> glen.html(200)
  |> promise.resolve
}

fn random(req: Request, ctx: Context) -> Promise(Response) {
  use <- glen.require_method(req, http.Get)
  glen.response(200)
  |> glen.text_body(int.random(dict.size(ctx.store)) |> int.to_string)
  |> glen.set_header("Access-Control-Allow-Origin", access_control_origin())
  |> promise.resolve
}

fn wrap_idx(idx: Int, size: Int) -> Int {
  case idx {
    _ if idx < 0 -> size - 1
    _ if idx >= size -> 0
    _ -> idx
  }
}

fn validate_idx(
  id: Int,
  size: Int,
  callback: fn(Int) -> Promise(Response),
) -> Promise(Response) {
  case id {
    _ if id < 0 || id >= size -> error("Index out of bounds.")
    _ -> callback(id)
  }
}

fn product_to_book(
  idx: Int,
  ctx: Context,
  callback: fn(Book) -> Promise(Response),
) -> Promise(Response) {
  case dict.get(ctx.store, idx) {
    Ok(prod) -> {
      let size = dict.size(ctx.store)
      callback(shared.Book(
        prod.description,
        prod.metadata.source,
        wrap_idx(idx - 1, size),
        wrap_idx(idx + 1, size),
      ))
    }
    Error(_) -> error("Unable to fetch book details.")
  }
}

fn book(req: Request, ctx: Context, id: Int) -> Promise(Response) {
  use <- glen.require_method(req, http.Get)
  use idx <- validate_idx(id, dict.size(ctx.store))
  use bk <- product_to_book(idx, ctx)
  glen.response(200)
  |> glen.set_header("content-type", "text/plain; charset=utf-8")
  |> glen.set_header("Access-Control-Allow-Origin", access_control_origin())
  |> glen.text_body(string.join(
    [
      int.to_string(id),
      bk.desc,
      bk.source,
      int.to_string(bk.prev),
      int.to_string(bk.next),
    ],
    with: "\n",
  ))
  |> promise.resolve
}

fn client_url(path: List(String)) -> String {
  let suffix = string.join(path, "/")
  case envoy.get("ENV") {
    Ok(val) if val == "dev" -> "http://localhost:1234/" <> suffix
    Ok(val) if val == "staging" -> "http://localhost:4000/" <> suffix

    Ok(_) | Error(_) -> "https://blinddateabook.com/" <> suffix
  }
}

fn access_control_origin() -> String {
  case envoy.get("ENV") {
    Ok(val) if val == "dev" -> "http://localhost:1234"
    Ok(val) if val == "staging" -> "http://localhost:4000"
    Ok(_) | Error(_) -> "https://blinddateabook.com"
  }
}

fn stripe(req: Request, ctx: Context, id: Int) -> Promise(Response) {
  use <- glen.require_method(req, http.Post)
  use idx <- validate_idx(id, dict.size(ctx.store))

  dict.get(ctx.store, idx)
  |> result.map(fn(prod) {
    checkout(
      prod.price_id,
      client_url(["success"]),
      client_url(["book", int.to_string(idx)]),
      client_url(["error"]),
    )
  })
  |> result.map(fn(prm: Promise(String)) {
    promise.await(prm, fn(url) { glen.redirect(url, 303) |> promise.resolve })
  })
  |> result.map_error(fn(_) { error("Unable to fetch book details.") })
  |> result.unwrap_both
}

fn error(msg: String) -> Promise(Response) {
  glen.response(400)
  |> glen.text_body(msg)
  |> promise.resolve
}

pub fn main() -> Promise(Nil) {
  use data <- promise.await(products())
  let store =
    array.to_list(data)
    |> list.index_map(fn(prod, idx) { #(idx, prod) })
    |> dict.from_list

  glen.serve(4000, handle_request(_, Context(store:)))
  |> promise.resolve
}
