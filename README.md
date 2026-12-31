# AsciiDoc Converter

A web service for converting AsciiDoc, built with Ruby 4, Sinatra, and ERB.

## Requirements

- Ruby 4.0.x (managed via [mise](https://mise.jdx.dev/))

## Setup

```sh
mise install
bundle install
```

## Run

```sh
bundle exec rackup
```

Then open http://localhost:9292

## Development

Auto-reload on file changes:

```sh
bundle exec rerun rackup
```

## Docker

Build and run the container:

```sh
docker build -t asciidoc-converter .
docker run -p 8080:8080 asciidoc-converter
```

Then open http://localhost:8080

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
