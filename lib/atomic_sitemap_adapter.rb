# SitemapGenerator::FileAdapter truncates the live file before writing, so a request could get an empty sitemap.
class AtomicSitemapAdapter
  def write(location, raw_data)
    data = location.gzip? ? ActiveSupport::Gzip.compress(raw_data) : raw_data

    FileUtils.mkdir_p(location.directory)
    File.atomic_write(location.path) { |file| file.write(data) }
  end
end
