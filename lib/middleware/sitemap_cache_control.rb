# public_file_server.headers caches everything in public/ for a year, but the sitemap changes under a fixed name.
class SitemapCacheControl
  PATH = '/sitemap.xml.gz'.freeze
  CACHE_CONTROL = 'public, max-age=3600'.freeze

  def initialize(app)
    @app = app
  end

  def call(env)
    status, headers, body = @app.call(env)
    headers['cache-control'] = CACHE_CONTROL if env['PATH_INFO'] == PATH && [200, 206, 304].include?(status)
    [status, headers, body]
  end
end
