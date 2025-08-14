import esgleam

pub fn main() {
  esgleam.new("./build/figbert")
  |> esgleam.entry("server.gleam")
  // Annoyingly this means "server" and is runtime independent
  |> esgleam.platform(esgleam.Node)
  |> esgleam.raw("--external:npm:stripe@^18.4.0")
  |> esgleam.kind(esgleam.Script)
  |> esgleam.minify(True)
  |> esgleam.bundle
}
