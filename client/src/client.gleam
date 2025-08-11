import gleam/http/response.{type Response}
import gleam/int
import gleam/io
import gleam/list
import gleam/result
import gleam/string
import lustre
import lustre/attribute as att
import lustre/effect.{type Effect}
import lustre/element.{type Element}
import lustre/element/html
import lustre/event
import rsvp
import shared.{type Book}

const server = "http://127.0.0.1:4000"

pub fn main() -> Nil {
  let app = lustre.application(init, update, view)
  let assert Ok(_) = lustre.start(app, "body", Nil)
  io.println("hi")
  Nil
}

type Model {
  Index
  BookPage(idx: Int, content: Book)
  AboutPage
  ErrorPage
}

type Msg {
  RandomBook
  NextBook
  PrevBook

  FollowBookRedirect(link: String)

  GoBook(idx: Int, content: Book)
  GoAbout
  GoIndex
  GoError
}

fn init(_args) -> #(Model, Effect(Msg)) {
  #(Index, effect.none())
}

fn harvest_line(
  l: List(String),
  callback: fn(String, List(String)) -> Msg,
) -> Msg {
  let top = list.first(l)
  let body = list.rest(l)
  case top, body {
    Ok(top), Ok(body) -> {
      callback(top, body)
    }
    _, _ -> GoError
  }
}

fn filter_err_response(
  resp: Result(Response(String), rsvp.Error),
  callback: fn(Response(String)) -> Msg,
) -> Msg {
  case resp {
    Ok(resp) -> callback(resp)
    Error(_) -> GoError
  }
}

fn handle_book_with_redirects(resp: Result(Response(String), rsvp.Error)) -> Msg {
  use resp <- filter_err_response(resp)
  case resp.status {
    ok if ok == 200 -> handle_book_response(resp.body)
    rdr if rdr == 300 -> {
      io.println("hi")
      list.key_find(resp.headers, "Location")
      |> result.map(FollowBookRedirect)
      |> result.map_error(fn(_) { GoError })
      |> result.unwrap_both
    }
    _ -> GoError
  }
}

fn handle_book_response(body: String) -> Msg {
  let src = string.split(body, on: "\n")

  use str_idx, src <- harvest_line(src)
  use desc, src <- harvest_line(src)
  use source, src <- harvest_line(src)
  use id, _ <- harvest_line(src)

  case int.parse(str_idx), int.parse(id) {
    Ok(idx), Ok(id) -> GoBook(idx, shared.Book(desc:, source:, id:))
    _, _ -> GoError
  }
}

fn update(model: Model, msg: Msg) -> #(Model, Effect(Msg)) {
  case msg {
    RandomBook -> {
      let effect =
        rsvp.expect_any_response(handle_book_with_redirects)
        |> rsvp.get(server <> "/random", _)

      #(model, effect)
    }
    NextBook -> {
      case model {
        BookPage(idx, _) -> {
          let effect =
            rsvp.expect_any_response(handle_book_with_redirects)
            |> rsvp.get(server <> "/book/" <> int.to_string(idx + 1), _)
          #(model, effect)
        }
        _ -> #(model, effect.none())
      }
    }
    PrevBook -> {
      case model {
        BookPage(idx, _) -> {
          let effect =
            rsvp.expect_any_response(handle_book_with_redirects)
            |> rsvp.get(server <> "/book/" <> int.to_string(idx - 1), _)
          #(model, effect)
        }
        _ -> #(model, effect.none())
      }
    }
    FollowBookRedirect(link) -> {
      let effect =
        rsvp.expect_any_response(handle_book_with_redirects)
        |> rsvp.get(link, _)
      #(model, effect)
    }

    GoAbout -> #(AboutPage, effect.none())
    GoIndex -> #(Index, effect.none())
    GoBook(idx, book) -> #(BookPage(idx, book), effect.none())
    GoError -> #(ErrorPage, effect.none())
  }
}

fn view(model: Model) -> Element(Msg) {
  case model {
    Index -> {
      element.fragment([
        title(),
        html.button([event.on_click(RandomBook)], [
          html.text("Browse the Library"),
        ]),
        html.button([event.on_click(GoAbout)], [
          html.text("About"),
        ]),
      ])
    }
    BookPage(_, bk) -> {
      element.fragment([
        title(),
        html.blockquote([], [
          html.text(bk.desc),
          html.footer([], [html.cite([], [html.text(bk.source)])]),
        ]),
        html.button([event.on_click(PrevBook)], [html.text("←")]),
        html.button([event.on_click(NextBook)], [html.text("→")]),
        html.button([], [html.text("I Want to Read This")]),
      ])
    }
    AboutPage -> {
      element.fragment([
        title(),
        html.p([], [html.text("Once upon a time at Telescope Coffee:")]),
        html.img([att.src(server <> "/static/cafe.jpg")]),
        html.p([], [
          html.text(
            "What a charming concept! And now here it is again,
            digitally. Or at least as digital as anything like this can
            be: really, it's a pretty embodied affair. Book
            recommendations that I asked for in-person, descriptions we
            hand-wrote, and a fulfillment plan that breaks down to \"I
            see your order and get the book off Amazon and forward it to
            you.\"",
          ),
        ]),
        html.p([], [
          html.text(
            "There's something almost romantic to the fuzzy borders
            where the worlds of bits and atoms meet.",
          ),
        ]),
        html.p([], [
          html.text(
            "I am deeply grateful to the people whose thoughtful work
            has made all this possible.",
          ),
        ]),
        html.p([], [
          html.text("Love,"),
          html.br([]),
          html.a([att.href("https://figbert.com")], [html.text("Benji")]),
        ]),
        html.button([event.on_click(GoIndex)], [html.text("Go Back Home")]),
      ])
    }
    ErrorPage ->
      element.fragment([
        title(),
        html.h2([], [html.text("Error")]),
        html.button([event.on_click(GoIndex)], [html.text("Back to Safety")]),
      ])
  }
}

fn title() -> Element(Msg) {
  html.header([], [
    html.h1([event.on_click(GoIndex)], [html.text("Blind Date A Book")]),
  ])
}
