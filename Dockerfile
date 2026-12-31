FROM ruby:4.0.6

WORKDIR /app

# Install dependencies first for better layer caching.
# Skip the development and test groups — not needed in production.
COPY Gemfile Gemfile.lock ./
RUN bundle config set --local without 'development test' && \
    bundle install

# Copy application code
COPY config.ru app.rb ./
COPY views ./views
COPY public ./public

EXPOSE 8080

CMD ["bundle", "exec", "rackup", "--host", "0.0.0.0", "--port", "8080"]
