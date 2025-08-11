import gleam/http/response.{type Response}
import gleam/int
import gleam/list
import gleam/result
import gleam/string
import lustre
import lustre/attribute as att
import lustre/effect.{type Effect}
import lustre/element.{type Element}
import lustre/event
import rsvp
import shared.{type Book}
import sketch.{type StyleSheet}
import sketch/css
import sketch/css/length.{em}
import sketch/lustre as sl
import sketch/lustre/element/html

const api_server = "http://127.0.0.1:4000/api"

const file_server = "http://127.0.0.1:4000/static"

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

// INIT

fn init(_args) -> #(Model, Effect(Msg)) {
  #(Index, effect.none())
}

// UPDATE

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
  use source, _ <- harvest_line(src)

  case int.parse(str_idx) {
    Ok(idx) -> GoBook(idx, shared.Book(desc:, source:))
    _ -> GoError
  }
}

fn update(model: Model, msg: Msg) -> #(Model, Effect(Msg)) {
  case msg {
    RandomBook -> {
      let effect =
        rsvp.expect_any_response(handle_book_with_redirects)
        |> rsvp.get(api_server <> "/random", _)

      #(model, effect)
    }
    NextBook -> {
      case model {
        BookPage(idx, _) -> {
          let effect =
            rsvp.expect_any_response(handle_book_with_redirects)
            |> rsvp.get(api_server <> "/book/" <> int.to_string(idx + 1), _)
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
            |> rsvp.get(api_server <> "/book/" <> int.to_string(idx - 1), _)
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

// VIEW

fn hover_anchor() -> List(css.Style) {
  [
    css.position("relative"),
    css.before([
      css.content("\"✘\""),
      css.position("absolute"),
      css.right(length.percent(100)),
      css.width(em(1.0)),
      css.opacity(0.0),
    ]),
    css.hover([css.before([css.opacity(100.0)])]),
  ]
}

fn quote() -> css.Class {
  css.class([css.margin(em(1.0)), css.margin_inline_start(em(0.0))])
}

fn button() -> css.Class {
  css.class([
    css.font_size(em(1.0)),
    css.padding_inline(em(0.4)),
    css.padding_block(em(0.2)),
    css.border("solid 1px"),
    css.border_radius(em(0.2)),
  ])
}

fn root() -> css.Class {
  css.class([
    css.font_family(
      "Iowan Old Style, Apple Garamond, Baskerville, Times New Roman, serif",
    ),
    css.max_width(length.ch(72.0)),
    css.margin_inline_("auto"),
    css.margin_block(em(2.0)),
  ])
}

fn title() -> Element(Msg) {
  html.header(css.class([css.margin_block_end(em(1.0))]), [], [
    html.h1(css.class([css.font_size(em(1.5))]), [event.on_click(GoIndex)], [
      html.a_([], [html.text("Blind Date A Book")]),
    ]),
  ])
}

fn view(model: Model, stylesheet: StyleSheet) -> Element(Msg) {
  use <- sl.render(stylesheet:, in: [sl.node()])

  case model {
    Index -> {
      html.main(root(), [], [
        title(),
        html.button(
          css.class([
            css.display("block"),
            css.background("none"),
            css.border("none"),
            css.color("gray"),
            css.padding_inline(em(0.0)),
            css.font_size(em(1.6)),
            css.font_weight("600"),
            css.letter_spacing("-0.02em"),
            ..hover_anchor()
          ]),
          [event.on_click(RandomBook)],
          [
            html.text("Browse the library"),
          ],
        ),
        html.button(
          css.class([
            css.display("block"),
            css.padding_inline(em(0.0)),
            css.border("none"),
            css.background("none"),
            css.font_size(em(1.3)),
            css.font_weight("400"),
            css.letter_spacing("-0.05em"),
            ..hover_anchor()
          ]),
          [event.on_click(GoAbout)],
          [
            html.text("About"),
          ],
        ),
      ])
    }
    BookPage(idx, bk) -> {
      html.main(root(), [], [
        title(),
        html.blockquote(quote(), [], [
          html.text(bk.desc),
          html.footer_([], [html.cite_([], [html.text(bk.source)])]),
        ]),
        html.div(
          css.class([css.display("flex"), css.justify_content("space-between")]),
          [],
          [
            html.span_([], [
              html.button(
                button(),
                [
                  event.on_click(PrevBook),
                  att.style("margin-inline-end", "0.5em"),
                ],
                [
                  html.text("←"),
                ],
              ),
              html.button(button(), [event.on_click(NextBook)], [
                html.text("→"),
              ]),
            ]),
            html.form_(
              [
                att.action(api_server <> "/stripe/" <> int.to_string(idx)),
                att.method("post"),
              ],
              [
                html.button(button(), [att.type_("submit")], [
                  html.text("I want to read this"),
                ]),
              ],
            ),
          ],
        ),
      ])
    }
    AboutPage -> {
      html.main(root(), [], [
        title(),
        html.p_([], [html.text("Once upon a time at Telescope Coffee:")]),
        html.img(css.class([css.max_width(length.percent(100))]), [
          att.src(file_server <> "/cafe.jpg"),
        ]),
        html.p_([], [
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
        html.p_([], [
          html.text(
            "There's something almost romantic to the fuzzy borders
            where the worlds of bits and atoms meet.",
          ),
        ]),
        html.p_([], [
          html.text(
            "I am deeply grateful to the people whose thoughtful work
            has made all this possible.",
          ),
        ]),
        html.p_([], [
          html.text("Love,"),
          html.br_([]),
          html.a_(
            [
              att.href("https://figbert.com"),
              att.rel("noopener"),
              att.target("_blank"),
            ],
            [
              html.text("Benji"),
            ],
          ),
        ]),
        html.button_([event.on_click(GoIndex)], [html.text("Go back home")]),
      ])
    }
    ErrorPage ->
      html.main(root(), [], [
        title(),
        html.h2_([], [html.text("Error")]),
        html.button_([event.on_click(GoIndex)], [html.text("Back to Safety")]),
      ])
  }
}

pub fn main() -> Nil {
  let assert Ok(stylesheet) = sl.setup()
  let assert Ok(_) =
    lustre.application(init, update, view(_, stylesheet))
    |> lustre.start("body", Nil)
  Nil
}
