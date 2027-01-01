FROM ruby:4.0.6

WORKDIR /app

# Install dependencies first for better layer caching.
# Skip the development and test groups — not needed in production.
COPY Gemfile Gemfile.lock ./
RUN bundle config set --local without 'development test' && \
    bundle install

# Copy application code
COPY config.ru app.rb ./
COPY lib ./lib
COPY views ./views
COPY public ./public

# Run as a non-root user. The app creates /app/tmp/pdfs on boot and writes
# generated PDFs there at runtime, so pre-create it owned by the app user
# (boot-time mkdir_p is then a no-op). Application code stays root-owned,
# i.e. read-only at runtime. Rack's upload tempfiles go to /tmp, which is
# world-writable. Port 8080 is unprivileged, so no extra capabilities needed.
# COPY preserves host permission bits — host files may be owner-only (0600),
# which would be unreadable for the app user, so normalize read access.
RUN useradd --create-home appuser && \
    mkdir -p /app/tmp/pdfs && \
    chmod -R a+rX /app && \
    chown -R appuser:appuser /app/tmp

USER appuser

EXPOSE 8080

# Optional: href for the "GitHub" footer link (rendered only when non-empty).
# Override at runtime with: -e GITHUB_REPO_URL=https://github.com/<owner>/<repo>
ENV GITHUB_REPO_URL="https://github.com/erdlet/asciidoc-to-pdf-web-converter"

# Optional: href for the "Legal notice" footer link; empty by default since a
# legal notice is not mandatory in every country. Rendered only when non-empty.
ENV LEGAL_NOTICE_URL=""

# Comma-separated list of hosts permitted in the Host header (host authorization
# against DNS rebinding). Required when running behind a reverse proxy that
# forwards a public domain; empty means Sinatra's environment defaults apply.
ENV PERMITTED_HOSTS=""

CMD ["bundle", "exec", "rackup", "--host", "0.0.0.0", "--port", "8080"]
