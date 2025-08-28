FROM ghcr.io/gleam-lang/gleam:v1.12.0-erlang-alpine AS builder
COPY . /code
RUN apk --no-cache add deno just nodejs \
  && cd /code \
  && just build-prod

FROM denoland/deno:alpine
COPY --from=builder /code/server/build/figbert/server.mjs /app/server.mjs
COPY --from=builder /code/server/static /app/static
ENV ENV=prod
WORKDIR /app
RUN apk add --no-cache tini
EXPOSE 4000
ENTRYPOINT ["tini", "--", "deno", "run", \
  "--allow-env=STRIPE_API_KEY,ENV", \
  "--allow-net=0.0.0.0:4000,api.stripe.com", \
  "--allow-read=static/client.min.mjs,static/cafe.jpg", \
  "server.mjs"]
