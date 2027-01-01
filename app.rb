require "sinatra"
require "asciidoctor-pdf"
require "securerandom"
require "fileutils"

set :root, File.dirname(__FILE__)
set :views, File.join(settings.root, "views")
set :public_folder, File.join(settings.root, "public")
# Optional footer link to the project's GitHub repository (rendered only when set).
set :github_repo_url, ENV["GITHUB_REPO_URL"]
# Optional footer link to the legal notice; empty by default.
set :legal_notice_url, ENV["LEGAL_NOTICE_URL"]

PDF_DIR = File.join(settings.root, "tmp", "pdfs")
FileUtils.mkdir_p(PDF_DIR)

# Streams a file as the response body and deletes it from disk once the
# download completed. If streaming aborts (e.g. client disconnects), the
# file is kept so the download can be retried.
class DeleteAfterDownload
  def initialize(path)
    @path = path
  end

  def each
    File.open(@path, "rb") do |file|
      while (chunk = file.read(16 * 1024))
        yield chunk
      end
    end
    FileUtils.rm_f(@path)
  end
end

# Deletes generated PDFs older than 24 hours from PDF_DIR. Called by the
# daily background thread below and directly from tests.
module PdfCleanup
  MAX_AGE_SECONDS = 86_400

  def self.call(dir: PDF_DIR, max_age: MAX_AGE_SECONDS)
    deleted = 0
    now = Time.now
    Dir.glob(File.join(dir, "*.pdf")).each do |file|
      next unless now - File.mtime(file) > max_age

      FileUtils.rm_f(file)
      deleted += 1
    end
    deleted
  end
end

# In-memory rate limiter: per IP, at most 10 upload/download requests
# per hour (sliding window), shared across both endpoints. State is
# process-local and resets on restart.
class RateLimiter
  LIMIT = 10
  WINDOW_SECONDS = 3600

  def initialize
    @hits = Hash.new { |h, ip| h[ip] = [] }
    @mutex = Mutex.new
  end

  # Records a hit for the IP; returns false once the limit is reached.
  def allow?(ip)
    @mutex.synchronize do
      now = Time.now
      hits = @hits[ip]
      hits.reject! { |t| now - t >= WINDOW_SECONDS }
      return false if hits.length >= LIMIT

      hits << now
      true
    end
  end

  # Clears all counters (used by tests).
  def reset!
    @mutex.synchronize { @hits.clear }
  end
end

RATE_LIMITER = RateLimiter.new

# Parses the PERMITTED_HOSTS environment variable into a list of allowed
# hosts for Sinatra's host authorization (DNS rebinding protection).
module PermittedHosts
  def self.parse(value)
    value.to_s.split(",").map(&:strip).reject(&:empty?)
  end
end

# Behind a reverse proxy the Host header carries the public domain, which
# Sinatra's default development allowlist (localhost and IPs only) rejects.
# PERMITTED_HOSTS is a comma-separated list of allowed hosts — a leading dot
# permits all subdomains. The list is exact; when unset or empty, Sinatra's
# environment defaults apply.
permitted_hosts = PermittedHosts.parse(ENV["PERMITTED_HOSTS"])
set :host_authorization, { permitted_hosts: permitted_hosts } unless permitted_hosts.empty?

# Janitor for expired PDFs: runs at boot and then every 24 hours so
# never-downloaded files do not accumulate. Only files older than 24
# hours are removed, so fresh uploads are never affected. Not started
# in the test environment.
configure :development, :production do
  Thread.new do
    loop do
      begin
        deleted = PdfCleanup.call
        puts "[pdf-cleanup] removed #{deleted} expired PDF(s)" if deleted.positive?
      rescue => e
        puts "[pdf-cleanup] failed: #{e.message}"
      end
      sleep PdfCleanup::MAX_AGE_SECONDS
    end
  end
end

helpers do
  def check_rate_limit!
    return if RATE_LIMITER.allow?(request.ip)

    halt 429, "Rate limit exceeded: at most #{RateLimiter::LIMIT} uploads and downloads per hour per IP. Please try again later.\n"
  end
end

before "/upload" do
  check_rate_limit!
end

before "/download/:token" do
  check_rate_limit!
end

get "/" do
  @title = "AsciiDoc Converter"
  erb :index
end

get "/privacy" do
  @title = "Data Privacy"
  erb :privacy
end

post "/upload" do
  file = params[:file]
  unless file.is_a?(Hash) && file[:tempfile]
    @error = "Please select a file to upload."
    @title = "AsciiDoc Converter"
    return erb :index
  end

  @filename = file[:filename]
  @content = file[:tempfile].read

  # Unique, traversal-safe base name derived from the original filename
  safe_name = File.basename(@filename, ".*").gsub(/[^\w\-]/, "_")
  safe_name = "document" if safe_name.empty?
  token = "#{safe_name}-#{SecureRandom.uuid[0..7]}"

  adoc_path = File.join(PDF_DIR, "#{token}.adoc")
  pdf_path = File.join(PDF_DIR, "#{token}.pdf")

  begin
    File.write(adoc_path, @content)
    Asciidoctor.convert_file(adoc_path, backend: "pdf", safe: :server, to_file: pdf_path)
    @token = token
    @title = "Upload Result"
    erb :upload
  rescue => e
    @error = "Conversion failed: #{e.message}"
    @title = "AsciiDoc Converter"
    erb :index
  ensure
    FileUtils.rm_f(adoc_path)
  end
end

get "/download/:token" do
  token = params[:token]
  halt 400 unless token.match?(/\A[\w\-]+\z/)

  pdf_path = File.join(PDF_DIR, "#{token}.pdf")
  halt 404, "Not found" unless File.exist?(pdf_path)

  content_type "application/pdf"
  attachment "#{token}.pdf"

  DeleteAfterDownload.new(pdf_path)
end
