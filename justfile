_client-helper cmd:
    @cd client && gleam run -m lustre/dev {{cmd}}

_server-helper $ENV:
    @cd server && gleam run --runtime deno

_build-client: (_client-helper "build app --minify --outdir=../server/static/")

run-dev-client: (_client-helper "start")

run-dev-server: (_server-helper "dev")

run-staging: _build-client (_server-helper "staging")

build-prod: _build-client
    @cd server && gleam build && gleam run -m esgleam/install && gleam run -m build

clean:
    rm -rf client/build
    rm -rf shared/build
    rm -rf server/build
    rm -f server/static/client.min.mjs
