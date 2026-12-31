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
