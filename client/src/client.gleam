import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/result
import gleam/string
import gleam/uri.{type Uri}
import lustre
import lustre/attribute as att
import lustre/effect.{type Effect}
import lustre/element.{type Element}
import modem
import plinth/browser/window
import rsvp
import shared.{type Book}
import sketch.{type StyleSheet}
import sketch/css
import sketch/css/length.{em}
import sketch/lustre as sl
import sketch/lustre/element/html

type Model {
  Index
  FetchingBookPage
  BookPage(idx: Int, content: Book)
  AboutPage
  ErrorPage
  SalePage
}

type Msg {
  RandomBook
  FetchBook(idx: Int)
  FetchBookWithRedirect(idx: Int)

  GoBook(idx: Int, content: Book)
  GoAbout
  GoIndex
  GoError
  GoSuccess
}

// UTILITIES

fn server_url() -> String {
  uri.parse(window.origin())
  |> result.map(fn(url) {
    case url.host {
      Some("127.0.0.1") | Some("localhost") -> {
        case url.port {
          Some(1234) -> "http://localhost:4000/"
          Some(_) | None -> "/"
        }
      }
      Some(_) | None -> "/"
    }
  })
  |> result.map_error(fn(_) { "/" })
  |> result.unwrap_both
}

fn api_route(path: List(String), index: Option(Int)) -> String {
  let suffix =
    index
    |> option.map(int.to_string)
    |> option.map(fn(idx) { "/" <> idx })
    |> option.unwrap("")
  server_url() <> "api/" <> string.join(path, "/") <> suffix
}

fn static_route(path: List(String)) -> String {
  server_url() <> "static/" <> string.join(path, "/")
}

// INIT

fn path_to_initial_model(
  path: Result(List(String), Nil),
  callback: fn(Model) -> #(Model, Effect(Msg)),
) -> #(Model, Effect(Msg)) {
  case path {
    Ok([]) -> callback(Index)
    Ok(["random"]) -> #(
      FetchingBookPage,
      effect.batch([
        modem.init(handle_url_change),
        effect.from(fn(dispatch) { dispatch(RandomBook) }),
      ]),
    )
    Ok(["book", idx]) ->
      case int.parse(idx) {
        Ok(idx) -> #(
          FetchingBookPage,
          effect.batch([
            modem.init(handle_url_change),
            effect.from(fn(dispatch) { dispatch(FetchBook(idx)) }),
          ]),
        )
        Error(_) -> callback(ErrorPage)
      }
    Ok(["about"]) -> callback(AboutPage)
    Ok(["success"]) -> callback(SalePage)
    _ -> callback(ErrorPage)
  }
}

fn init(_args: Nil) -> #(Model, Effect(Msg)) {
  let route =
    modem.initial_uri()
    |> result.map(fn(uri) { uri.path_segments(uri.path) })
  use model <- path_to_initial_model(route)

  #(model, modem.init(handle_url_change))
}

// UPDATE

fn handle_url_change(uri: Uri) -> Msg {
  case uri.path_segments(uri.path) {
    [] -> GoIndex
    ["random"] -> RandomBook
    ["book", idx] ->
      case int.parse(idx) {
        Ok(idx) -> FetchBook(idx)
        Error(_) -> GoError
      }
    ["about"] -> GoAbout
    ["success"] -> GoSuccess
    _ -> GoError
  }
}

fn harvest_line(
  l: List(String),
  callback: fn(String, List(String)) -> Msg,
) -> Msg {
  let top = list.first(l)
  let body = list.rest(l)
  case top, body {
    Ok(top), Ok(body) -> callback(top, body)
    _, _ -> GoError
  }
}

fn filter_err_response(
  resp: Result(String, rsvp.Error),
  callback: fn(String) -> Msg,
) -> Msg {
  case resp {
    Ok(resp) -> callback(resp)
    Error(_) -> GoError
  }
}

fn handle_book_response(body: Result(String, rsvp.Error)) -> Msg {
  use body <- filter_err_response(body)
  let src = string.split(body, on: "\n")

  use str_idx, src <- harvest_line(src)
  use desc, src <- harvest_line(src)
  use source, src <- harvest_line(src)
  use str_prev, src <- harvest_line(src)
  use str_next, _ <- harvest_line(src)

  case int.parse(str_idx), int.parse(str_prev), int.parse(str_next) {
    Ok(idx), Ok(prev), Ok(next) ->
      GoBook(idx, shared.Book(desc:, source:, prev:, next:))
    _, _, _ -> GoError
  }
}

fn handle_random_response(body: Result(String, rsvp.Error)) -> Msg {
  use body <- filter_err_response(body)
  case int.parse(string.trim(body)) {
    Ok(idx) -> FetchBookWithRedirect(idx)
    Error(_) -> GoError
  }
}

fn update(model: Model, msg: Msg) -> #(Model, Effect(Msg)) {
  case msg {
    RandomBook -> {
      let effect =
        rsvp.expect_text(handle_random_response)
        |> rsvp.get(api_route(["random"], None), _)
      #(FetchingBookPage, effect)
    }
    FetchBook(idx) -> {
      let effect =
        rsvp.expect_text(handle_book_response)
        |> rsvp.get(api_route(["book"], Some(idx)), _)
      #(model, effect)
    }
    FetchBookWithRedirect(idx) -> #(
      model,
      modem.push("/book/" <> int.to_string(idx), None, None),
    )

    GoAbout -> #(AboutPage, effect.none())
    GoIndex -> #(Index, effect.none())
    GoBook(idx, book) -> #(BookPage(idx, book), effect.none())
    GoError -> #(ErrorPage, effect.none())
    GoSuccess -> #(SalePage, effect.none())
  }
}

// VIEW

fn quote() -> css.Class {
  css.class([css.margin(em(1.0)), css.margin_inline_start(em(0.0))])
}

fn index_link_style() -> css.Class {
  css.class([
    css.display("block"),
    css.padding(em(0.0)),
    css.border("none"),
    css.background("none"),
    css.font_size(em(1.3)),
    css.font_weight("400"),
    css.letter_spacing("-0.05em"),
    css.position("relative"),
    css.before([
      css.content("\"✘\""),
      css.position("absolute"),
      css.right(length.percent(100)),
      css.width(em(1.0)),
      css.opacity(0.0),
    ]),
    css.hover([css.before([css.opacity(100.0)])]),
    ..hover_link()
  ])
}

fn outline_btn_style() -> css.Class {
  css.class([
    css.color("inherit"),
    css.text_decoration("none"),
    css.font_size(em(1.0)),
    css.padding_inline(em(0.4)),
    css.padding_block(em(0.2)),
    css.border("solid 1px"),
    css.border_radius(em(0.2)),
    css.background("none"),
  ])
}

fn hover_link() -> List(css.Style) {
  [
    css.color("inherit"),
    css.text_decoration("none"),
    css.hover([
      css.text_decoration("underline"),
    ]),
  ]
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
    html.h1(css.class([css.font_size(em(1.5))]), [], [
      html.a(css.class(hover_link()), [att.href("/")], [
        html.text("Blind Date A Book"),
      ]),
    ]),
  ])
}

fn basic_page(contents: Element(Msg), back: String) -> Element(Msg) {
  html.main(root(), [], [
    title(),
    contents,
    html.a(outline_btn_style(), [att.href("/")], [
      html.text(back),
    ]),
  ])
}

fn view(model: Model, stylesheet: StyleSheet) -> Element(Msg) {
  use <- sl.render(stylesheet:, in: [sl.node()])

  case model {
    Index -> {
      html.main(root(), [], [
        title(),
        html.a(index_link_style(), [att.href("/random")], [
          html.text("Browse the library"),
        ]),
        html.a(index_link_style(), [att.href("/about")], [
          html.text("About"),
        ]),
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
              html.a(
                outline_btn_style(),
                [
                  att.href("/book/" <> int.to_string(bk.prev)),
                  att.style("margin-inline-end", "0.5em"),
                ],
                [html.text("←")],
              ),
              html.a(
                outline_btn_style(),
                [att.href("/book/" <> int.to_string(bk.next))],
                [html.text("→")],
              ),
            ]),
            html.form_(
              [
                att.action(api_route(["stripe"], Some(idx))),
                att.method("post"),
              ],
              [
                html.button(outline_btn_style(), [att.type_("submit")], [
                  html.text("I want to read this"),
                ]),
              ],
            ),
          ],
        ),
      ])
    }
    AboutPage -> {
      basic_page(
        html.div_([], [
          html.p_([], [html.text("Once upon a time at Telescope Coffee:")]),
          html.img(css.class([css.max_width(length.percent(100))]), [
            att.src(static_route(["cafe.jpg"])),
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
              [html.text("Benji")],
            ),
          ]),
        ]),
        "Go back home",
      )
    }
    FetchingBookPage ->
      basic_page(
        html.p(css.class([css.font_weight("100")]), [], [
          html.text("Combing the shelves for your request..."),
        ]),
        "Back home",
      )
    ErrorPage ->
      basic_page(
        html.p(css.class([css.color("red"), css.font_weight("bold")]), [], [
          html.text("Error: "),
          html.span(
            css.class([css.color("initial"), css.font_weight("100")]),
            [],
            [
              html.text(
                "I sincerely apologize for this mishap. It might happen
                again, no promises.",
              ),
            ],
          ),
        ]),
        "Back to safety",
      )
    SalePage ->
      basic_page(
        html.p(css.class([css.font_weight("bold")]), [], [
          html.text("Purchase successful: "),
          html.span(
            css.class([css.color("initial"), css.font_weight("100")]),
            [],
            [
              html.text(
                "I'll head over to the book store. Thank you for your
                patronage.",
              ),
            ],
          ),
        ]),
        "Back home",
      )
  }
}

pub fn main() -> Nil {
  let assert Ok(stylesheet) = sl.setup()
  let assert Ok(_) =
    lustre.application(init, update, view(_, stylesheet))
    |> lustre.start("body", Nil)
  Nil
}
