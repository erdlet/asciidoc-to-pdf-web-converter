require "sinatra"
require "asciidoctor-pdf"
require "securerandom"
require "fileutils"

set :root, File.dirname(__FILE__)
set :views, File.join(settings.root, "views")
set :public_folder, File.join(settings.root, "public")

PDF_DIR = File.join(settings.root, "tmp", "pdfs")
FileUtils.mkdir_p(PDF_DIR)

get "/" do
  @title = "AsciiDoc Converter"
  erb :index
end

post "/upload" do
  unless params[:file] && params[:file][:tempfile]
    @error = "Please select a file to upload."
    @title = "AsciiDoc Converter"
    return erb :index
  end

  @filename = params[:file][:filename]
  @content = params[:file][:tempfile].read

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

  send_file pdf_path, filename: "#{token}.pdf", type: "application/pdf"
end
