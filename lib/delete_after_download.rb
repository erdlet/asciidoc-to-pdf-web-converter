require "fileutils"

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
