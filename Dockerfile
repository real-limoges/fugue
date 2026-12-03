# Build stage
# Keep in step with .tool-versions and .github/workflows/ci.yml.
FROM hexpm/elixir:1.20.4-erlang-29.1-alpine-3.24.2 AS builder

# Install system dependencies needed for compilation and assets (Node.js)
RUN apk add --no-cache build-base nodejs npm git ca-certificates

WORKDIR /app

# Install hex + rebar
RUN mix local.hex --force && mix local.rebar --force

ENV MIX_ENV=prod

# Copy the full source
COPY . .

RUN mix deps.get --only prod
RUN npm install --prefix assets
RUN mix compile

RUN mix assets.deploy
RUN mix release

# Runner stage: minimal runtime image
# Same Alpine as the builder, so the release links against the same libs.
FROM alpine:3.24.2 AS runner

# Only the shared libraries ERTS links against: zlib for beam.smp, libcrypto3
# for :crypto, ncurses-libs for the tty NIF, libstdc++ for the JIT.
# lksctp-tools: OTP 29 warns at boot when libsctp is missing, though nothing
# here uses SCTP. The app makes no outbound TLS calls, so there is no
# ca-certificates. apk-tools goes last, so the image has no package manager;
# each library is named here so removing apk-tools cannot take one with it.
RUN apk add --no-cache zlib libcrypto3 ncurses-libs libstdc++ lksctp-tools && \
    apk del --no-cache apk-tools

# Unprivileged user. /app stays owned by root, so the app cannot change its
# own code.
RUN adduser -S -D -H -u 10001 fugue

ENV LANG=C.UTF-8
# No Erlang distribution: no EPMD, no node name, nothing for a remote shell to
# attach to. Cloud Run has no way to reach one anyway.
ENV RELEASE_DISTRIBUTION=none
# The release writes its runtime sys.config here at boot; /app is read-only to
# the fugue user.
ENV RELEASE_TMP=/tmp

WORKDIR /app

# Copy the built release from the builder stage
COPY --from=builder /app/_build/prod/rel/fugue ./

# Copy the entrypoint script
COPY --chmod=755 docker-entrypoint.sh /docker-entrypoint.sh

USER fugue

EXPOSE 4000

ENTRYPOINT ["/docker-entrypoint.sh"]
