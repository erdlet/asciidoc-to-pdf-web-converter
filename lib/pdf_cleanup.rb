require "fileutils"

# Deletes generated PDFs older than max_age seconds from the given directory.
# Called by the daily background thread in app.rb and directly from tests.
module PdfCleanup
  MAX_AGE_SECONDS = 86_400

  def self.call(dir:, max_age: MAX_AGE_SECONDS)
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
