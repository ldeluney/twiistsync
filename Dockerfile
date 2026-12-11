# syntax=docker/dockerfile:1

FROM rust:1-slim-bookworm AS builder
WORKDIR /build

# Cache dependencies separately from source changes
COPY Cargo.toml Cargo.lock ./
RUN mkdir src && echo "fn main() {}" > src/main.rs \
    && cargo build --release --locked \
    && rm -rf src

COPY src ./src
RUN touch src/main.rs && cargo build --release --locked

FROM debian:bookworm-slim AS runtime

# CA certificates are required for HTTPS calls to Twiist, Nightscout, and Tidepool
RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates \
    && rm -rf /var/lib/apt/lists/*

RUN useradd --system --uid 10001 --create-home --home-dir /home/twiist twiist \
    && mkdir -p /config /state/twiistsync \
    && chown -R twiist:twiist /state

COPY --from=builder /build/target/release/twiistsync /usr/local/bin/twiistsync

ENV XDG_STATE_HOME=/state
USER twiist
WORKDIR /home/twiist

ENTRYPOINT ["/usr/local/bin/twiistsync"]
CMD ["--config", "/config/config.json", "-vv", "--daemon", "--poll-interval-secs", "300", "--backfill", "7", "--tidepool-refresh-secs", "86400"]
