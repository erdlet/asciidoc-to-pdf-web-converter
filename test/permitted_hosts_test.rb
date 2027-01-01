require_relative "test_helper"
require_relative "../lib/permitted_hosts"

class PermittedHostsTest < Minitest::Test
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
