import gleam/dict.{type Dict}
import gleam/int
import gleam/javascript/array.{type Array}
import gleam/javascript/promise.{type Promise}
import gleam/list
import gleam/string
import glen.{type Request, type Response}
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
        Ok(id) -> book(ctx, id)
        Error(_) -> error()
      }
    }
    ["api", "stripe", id] -> {
      case int.parse(id) {
        Ok(id) -> stripe(ctx, id)
        Error(_) -> error()
      }
    }
    _ -> glen.response(404) |> promise.resolve
  }
}

fn random(_req: Request, ctx: Context) -> Promise(Response) {
  int.random(dict.size(ctx.store))
  |> int.to_string
  |> string.append("/api/book/", _)
  |> glen.redirect(303)
  |> glen.set_header("Access-Control-Allow-Origin", "*")
  |> promise.resolve
}

fn index(
  id: Int,
  size: Int,
  callback: fn(Int) -> Promise(Response),
) -> Promise(Response) {
  case id {
    _ if id < 0 ->
      glen.redirect("/api/book/" <> int.to_string(size - 1), 303)
      |> glen.set_header("Access-Control-Allow-Origin", "*")
      |> promise.resolve
    _ if id >= size ->
      glen.redirect("/api/book/0", 303)
      |> glen.set_header("Access-Control-Allow-Origin", "*")
      |> promise.resolve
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
      callback(shared.Book(prod.description, prod.metadata.source))
    }
    Error(_) -> error()
  }
}

fn book(ctx: Context, id: Int) -> Promise(Response) {
  use idx <- index(id, dict.size(ctx.store))

  use bk <- product_to_book(idx, ctx)
  glen.response(200)
  |> glen.set_header("content-type", "text/plain; charset=utf-8")
  |> glen.set_header("Access-Control-Allow-Origin", "*")
  |> glen.text_body(string.join(
    [
      int.to_string(id),
      bk.desc,
      bk.source,
    ],
    with: "\n",
  ))
  |> promise.resolve
}

fn stripe(ctx: Context, id: Int) -> Promise(Response) {
  let size = dict.size(ctx.store)
  case id {
    invalid if invalid < 0 || invalid >= size -> error()
    valid -> {
      case dict.get(ctx.store, valid) {
        Ok(prod) -> {
          let local = "http://localhost:1234"
          checkout(prod.price_id, local, local, local)
          |> promise.await(fn(url) {
            glen.redirect(url, 303)
            |> promise.resolve
          })
        }
        Error(_) -> error()
      }
    }
  }
}

fn error() -> Promise(Response) {
  glen.response(400)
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
