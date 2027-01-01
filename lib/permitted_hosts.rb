# Parses the PERMITTED_HOSTS environment variable into a list of allowed
# hosts for Sinatra's host authorization (DNS rebinding protection).
module PermittedHosts
  def self.parse(value)
    value.to_s.split(",").map(&:strip).reject(&:empty?)
  end
end
