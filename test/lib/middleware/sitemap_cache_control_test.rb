require 'test_helper'
require Rails.root.join('lib/middleware/sitemap_cache_control')

class SitemapCacheControlTest < ActiveSupport::TestCase
  LONG_CACHE = 'public, max-age=31556952'.freeze

  def setup
    @root = Dir.mktmpdir
    File.write(File.join(@root, 'sitemap.xml.gz'), 'sitemap')
  end

  def teardown
    FileUtils.remove_entry(@root)
  end

  def test_shortens_cache_for_the_sitemap
    assert_equal 'public, max-age=3600', cache_control_for('/sitemap.xml.gz')
  end

  def test_shortens_cache_for_range_requests
    app = Rack::Files.new(@root, { 'cache-control' => LONG_CACHE })
    env = Rack::MockRequest.env_for('/sitemap.xml.gz', 'HTTP_RANGE' => 'bytes=0-3')
    status, headers, = SitemapCacheControl.new(app).call(env)

    assert_equal 206, status
    assert_equal 'public, max-age=3600', headers['cache-control']
  end

  def test_keeps_cache_for_other_files
    assert_equal LONG_CACHE, cache_control_for('/robots.txt')
  end

  def test_does_not_cache_a_missing_sitemap
    assert_equal 'no-cache', cache_control_for('/sitemap.xml.gz', status: 404, cache_control: 'no-cache')
  end

  private

  def cache_control_for(path, status: 200, cache_control: LONG_CACHE)
    app = ->(_env) { [status, { 'cache-control' => cache_control }, []] }
    SitemapCacheControl.new(app).call(Rack::MockRequest.env_for(path))[1]['cache-control']
  end
end
