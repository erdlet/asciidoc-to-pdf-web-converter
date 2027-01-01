require_relative "test_helper"
require_relative "../lib/rate_limiter"

class RateLimiterTest < Minitest::Test
  def test_rate_limiter_denies_eleventh_hit_per_ip
    limiter = RateLimiter.new

    10.times { assert limiter.allow?("192.0.2.1") }
    refute limiter.allow?("192.0.2.1"), "Expected the 11th hit within an hour to be denied"
    assert limiter.allow?("192.0.2.2"), "Expected a different IP to be unaffected"
  end
end
