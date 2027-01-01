ENV["RACK_ENV"] = "test"

require "minitest/autorun"
require "rack/test"
require "tmpdir"
require_relative "../app"

class AppTest < Minitest::Test
  include Rack::Test::Methods

  def app
    Sinatra::Application
  end

  def setup
    RATE_LIMITER.reset!
  end

  def test_get_root_loads_the_upload_form
    get "/"

    assert last_response.ok?, "Expected GET / to return 200, got #{last_response.status}"

    body = last_response.body
    assert_includes body, '<form action="/upload" method="post" enctype="multipart/form-data">'
    assert_includes body, '<input type="file" id="file" name="file" accept=".adoc,.asciidoc,.txt">'
    assert_includes body, '<button type="submit">Upload</button>'
  end

  def test_post_upload_without_file_param_shows_error
    post "/upload"

    assert last_response.ok?
    assert_includes last_response.body, "Please select a file to upload."
  end

  def test_post_upload_with_empty_file_param_shows_error
    post "/upload", file: ""

    assert last_response.ok?
    assert_includes last_response.body, "Please select a file to upload."
  end

  def test_post_upload_with_string_file_param_shows_error
    post "/upload", file: "not_a_file"

    assert last_response.ok?
    assert_includes last_response.body, "Please select a file to upload."
  end

  def test_post_upload_with_valid_file
    token = nil

    Dir.mktmpdir do |dir|
      path = File.join(dir, "test.adoc")
      File.write(path, "= Test Document\n\nHello *world*")

      post "/upload", file: Rack::Test::UploadedFile.new(path, "text/plain")

      assert last_response.ok?
      body = last_response.body
      assert_includes body, "test.adoc"
      token = body[%r{/download/([\w-]+)}, 1]
      refute_nil token, "Expected a download link in the response"
      assert File.exist?(File.join(PDF_DIR, "#{token}.pdf")), "Expected the PDF to be generated"
    end
  ensure
    FileUtils.rm_f(File.join(PDF_DIR, "#{token}.pdf")) if token
  end

  def test_download_deletes_pdf_after_successful_download
    token = nil

    Dir.mktmpdir do |dir|
      path = File.join(dir, "test.adoc")
      File.write(path, "= Test Document\n\nHello *world*")

      post "/upload", file: Rack::Test::UploadedFile.new(path, "text/plain")
      token = last_response.body[%r{/download/([\w-]+)}, 1]
      refute_nil token, "Expected a download link in the response"
    end

    pdf_path = File.join(PDF_DIR, "#{token}.pdf")
    assert File.exist?(pdf_path), "Expected the PDF to exist before download"

    get "/download/#{token}"

    assert last_response.ok?
    assert_includes last_response.content_type, "application/pdf"
    assert_equal "%PDF", last_response.body[0..3]
    refute File.exist?(pdf_path), "Expected the PDF to be deleted after download"

    get "/download/#{token}"
    assert_equal 404, last_response.status, "Expected a second download to 404 after deletion"
  ensure
    FileUtils.rm_f(File.join(PDF_DIR, "#{token}.pdf")) if token
  end

  def test_pdf_cleanup_removes_only_expired_files
    Dir.mktmpdir do |dir|
      old_file = File.join(dir, "old.pdf")
      fresh_file = File.join(dir, "fresh.pdf")
      File.write(old_file, "old")
      File.write(fresh_file, "fresh")
      two_days_ago = Time.now - 2 * 86_400
      File.utime(two_days_ago, two_days_ago, old_file)

      deleted = PdfCleanup.call(dir: dir)

      assert_equal 1, deleted
      refute File.exist?(old_file), "Expected the expired PDF to be deleted"
      assert File.exist?(fresh_file), "Expected the fresh PDF to be kept"
    end
  end

  def test_get_privacy_page_declares_storage_and_clearing
    get "/privacy"

    assert last_response.ok?
    body = last_response.body
    assert_includes body, "Data Privacy"
    assert_includes body, "deleted immediately"
    assert_includes body, "24 hours"
    refute_includes body, 'href="/privacy"', "Expected no self-link on the privacy page"
  end

  def test_index_links_to_privacy_page
    get "/"

    assert last_response.ok?
    assert_includes last_response.body, 'href="/privacy"'
  end

  def test_rate_limiter_denies_eleventh_hit_per_ip
    limiter = RateLimiter.new

    10.times { assert limiter.allow?("192.0.2.1") }
    refute limiter.allow?("192.0.2.1"), "Expected the 11th hit within an hour to be denied"
    assert limiter.allow?("192.0.2.2"), "Expected a different IP to be unaffected"
  end

  def test_uploads_and_downloads_share_one_rate_limit
    token = nil

    Dir.mktmpdir do |dir|
      path = File.join(dir, "test.adoc")
      File.write(path, "= Test Document\n\nHello *world*")
      post "/upload", file: Rack::Test::UploadedFile.new(path, "text/plain")
      token = last_response.body[%r{/download/([\w-]+)}, 1]
      refute_nil token, "Expected a download link in the response"
    end

    get "/download/#{token}"
    assert last_response.ok?

    8.times { get "/download/#{token}" }
    assert_equal 404, last_response.status

    get "/download/#{token}"
    assert_equal 429, last_response.status
    assert_includes last_response.body, "Rate limit exceeded"

    get "/download/#{token}", {}, { "REMOTE_ADDR" => "203.0.113.9" }
    assert_equal 404, last_response.status, "Expected a different IP to be unaffected"
  ensure
    FileUtils.rm_f(File.join(PDF_DIR, "#{token}.pdf")) if token
  end

  def test_github_link_hidden_when_not_configured
    Sinatra::Application.set :github_repo_url, ""

    get "/"

    assert last_response.ok?
    refute_includes last_response.body, ">GitHub</a>"
  end

  def test_github_link_shown_when_configured
    Sinatra::Application.set :github_repo_url, "https://github.com/example/repo"

    get "/"

    assert last_response.ok?
    assert_includes last_response.body, 'href="https://github.com/example/repo"'
    assert_includes last_response.body, 'target="_blank"'
    assert_includes last_response.body, ">GitHub</a>"
  ensure
    Sinatra::Application.set :github_repo_url, ""
  end

  def test_legal_notice_link_hidden_when_not_configured
    Sinatra::Application.set :legal_notice_url, ""

    get "/"

    assert last_response.ok?
    refute_includes last_response.body, ">Legal notice</a>"
  end

  def test_legal_notice_link_shown_when_configured
    Sinatra::Application.set :legal_notice_url, "https://example.com/legal-notice"

    get "/"

    assert last_response.ok?
    assert_includes last_response.body, 'href="https://example.com/legal-notice"'
    assert_includes last_response.body, ">Legal notice</a>"
  ensure
    Sinatra::Application.set :legal_notice_url, ""
  end

  def test_permitted_hosts_parse
    assert_equal [], PermittedHosts.parse(nil)
    assert_equal [], PermittedHosts.parse("")
    assert_equal ["example.com"], PermittedHosts.parse("example.com")
    assert_equal ["a.com", "b.com"], PermittedHosts.parse(" a.com , b.com,,")
  end

  def test_permitted_hosts_env_configures_host_authorization
    # Boots a fresh app process with PERMITTED_HOSTS set, since Sinatra
    # builds the middleware stack once at boot — mutating the setting in
    # this process would not rebuild it.
    script = <<~'RUBY'
      require "./app"
      require "rack/test"
      session = Rack::Test::Session.new(Rack::MockSession.new(Sinatra::Application))
      session.get("/", {}, { "HTTP_HOST" => "example.com" })
      print "listed=#{session.last_response.status} "
      session.get("/", {}, { "HTTP_HOST" => "unlisted.example.org" })
      print "unlisted=#{session.last_response.status}"
    RUBY

    output = IO.popen(
      { "PERMITTED_HOSTS" => "example.com" },
      ["bundle", "exec", "ruby", "-e", script],
      chdir: File.expand_path("..", __dir__),
      &:read
    )

    assert_includes output, "listed=200"
    assert_includes output, "unlisted=403"
  end
end
