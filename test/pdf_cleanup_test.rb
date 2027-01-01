require_relative "test_helper"
require_relative "../lib/pdf_cleanup"

class PdfCleanupTest < Minitest::Test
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
end
