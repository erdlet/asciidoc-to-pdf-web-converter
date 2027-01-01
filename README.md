# AsciiDoc Converter

A simple web service for converting AsciiDoc, built with Ruby 4, Sinatra, and ERB.

## Requirements

- Ruby 4.0.x (managed via [mise](https://mise.jdx.dev/))

## Setup

```sh
mise install
bundle install
```

## Configuration

### `GITHUB_REPO_URL`

Optional URL for the "GitHub" link shown next to "Data Privacy" in the
footer of every page. The link is rendered only when the variable is set
to a non-empty value; unset or empty means no link.

- Local runs: export it before starting the server, e.g.
  `GITHUB_REPO_URL=https://github.com/<owner>/<repo> bundle exec rackup`.
- Docker/Podman: both images default it to this repository's URL; override
  at runtime with `-e GITHUB_REPO_URL=https://github.com/<owner>/<repo>`,
  or set it to an empty value to hide the link.

### `LEGAL_NOTICE_URL`

Optional URL for the "Legal notice" link shown in the footer.
Empty by default — a legal notice is not mandatory in every country.
Rendered only when set to a non-empty value; override at runtime with
`-e LEGAL_NOTICE_URL=https://example.com/legal-notice`.

### `PERMITTED_HOSTS`

Comma-separated list of hostnames permitted in the `Host` header (Sinatra's
host authorization against DNS rebinding). Needed when running behind a
reverse proxy that forwards a public domain — otherwise such requests are
rejected with 403 "Host not permitted" in development mode. When unset or
empty, Sinatra's environment defaults apply (localhost and IP addresses in
development, all hosts otherwise). An entry starting with a dot permits all
subdomains. The list is exact: unlisted hosts are rejected, so add
`localhost` too if you need direct local access. Example:
`PERMITTED_HOSTS=localhost,example.com,.example.org`.

## Run on local machine

```sh
bundle exec rackup
```

Then open http://localhost:9292.

## Development

Auto-reload on file changes:

```sh
bundle exec rerun rackup
```

## Tests

Run the whole test suite (minitest + rack-test):

```sh
bundle exec ruby test/all.rb
```

Each test file also runs standalone, e.g. `bundle exec ruby test/app_test.rb`.
Route tests live in `test/app_test.rb`; the classes in `lib/` have their own
test files (`rate_limiter_test.rb`, `pdf_cleanup_test.rb`,
`permitted_hosts_test.rb`).

## Docker

Build and run the container:

```sh
docker build -t asciidoc-converter .
docker run -p 8080:8080 asciidoc-converter
```

Then open http://localhost:8080.

## Podman

The same `Dockerfile` works with Podman — no changes needed:

```sh
podman build -t asciidoc-converter .
podman run -p 8080:8080 asciidoc-converter
```

Then open http://localhost:8080

For rootless Podman with automatic port publishing on the host:

```sh
podman run -d -p 8080:8080 --name asciidoc-converter asciidoc-converter
podman logs -f asciidoc-converter
```

Stop and remove:

```sh
podman stop asciidoc-converter
podman rm asciidoc-converter
```

## Docker Development (live reload)

Use `Dockerfile.dev` to mount the host directory into the container. Code changes on the host are reflected immediately — `rerun` restarts the server on each save.

```sh
podman build -f Dockerfile.dev -t asciidoc-converter-dev .
podman run --rm -v "$(pwd):/app" -p 8080:8080 asciidoc-converter-dev
```

Or with Docker:

```sh
docker build -f Dockerfile.dev -t asciidoc-converter-dev .
docker run --rm -v "$(pwd):/app" -p 8080:8080 asciidoc-converter-dev
```

Then open http://localhost:8080. Edit any file in `views/`, `public/`, `lib/`, or `app.rb` — the server restarts automatically.

## Maintenance

A background thread deletes generated PDFs older than 24 hours from
`tmp/pdfs/` at boot and then once per day, so files that are never
downloaded do not accumulate. Fresh uploads are never affected. Runs in
all environments except test; no configuration needed.

## Rate limiting

Each IP address can perform at most 10 uploads and downloads per hour
(shared budget, sliding window); exceeding the limit returns HTTP 429.
Counters are held in memory and reset on restart. Clients behind a
proxy are only distinguished when it sets `X-Forwarded-For`.

## CI

GitHub Actions (`.github/workflows/ci.yml`) runs the test suite on every
push and pull request. On pushes to `main`, it also builds the Docker
image and pushes it to the GitHub Container Registry as
`ghcr.io/<owner>/<repo>:latest` and `:<git-sha>`, authenticated with the
repository's `GITHUB_TOKEN` — no extra secrets required. The package is
created private by default; change its visibility in the GitHub package
settings if it should be public.

## License

This project is licensed under the MIT License — see the [LICENSE](LICENSE) file for details.
