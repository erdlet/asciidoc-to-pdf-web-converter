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
