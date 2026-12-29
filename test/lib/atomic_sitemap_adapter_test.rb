require 'test_helper'

class AtomicSitemapAdapterTest < ActiveSupport::TestCase
  def setup
    @root = Dir.mktmpdir
  end

  def teardown
    FileUtils.remove_entry(@root)
  end

  def test_writes_gzipped_data_into_a_missing_directory
    location = location_for('sitemap.xml.gz', sitemaps_path: 'nested/')
    AtomicSitemapAdapter.new.write(location, '<urlset/>')

    assert_equal '<urlset/>', ActiveSupport::Gzip.decompress(File.binread(location.path))
  end

  def test_writes_plain_data_when_not_gzipped
    location = location_for('sitemap.xml')
    AtomicSitemapAdapter.new.write(location, '<urlset/>')

    assert_equal '<urlset/>', File.read(location.path)
  end

  def test_replaces_the_file_without_truncating_it
    location = location_for('sitemap.xml')
    File.write(location.path, 'previous')

    File.open(location.path) do |in_flight_response|
      AtomicSitemapAdapter.new.write(location, 'updated')

      assert_equal 'previous', in_flight_response.read
    end
    assert_equal 'updated', File.read(location.path)
  end

  private

  def location_for(filename, **)
    SitemapGenerator::SitemapLocation.new(filename:, public_path: @root, host: 'https://example.com', **)
  end
end
