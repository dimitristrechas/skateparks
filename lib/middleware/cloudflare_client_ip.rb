require 'ipaddr'

# Any Cloudflare customer can send CF-Connecting-IP to the server from a Worker, so a Cloudflare address proves nothing.
# Only our zone knows the secret, which a request header transform rule adds to every request.
class CloudflareClientIp
  SECRET_HEADER = 'HTTP_X_ORIGIN_AUTH'.freeze

  def initialize(app, secret)
    @app = app
    @secret = secret
  end

  def call(env)
    trusted = trusted?(env.delete(SECRET_HEADER))
    client_ip = parse_ip(env['HTTP_CF_CONNECTING_IP'])
    env['HTTP_X_FORWARDED_FOR'] = client_ip.to_s if trusted && client_ip
    @app.call(env)
  end

  private

  def trusted?(value)
    @secret.present? && value.present? && ActiveSupport::SecurityUtils.secure_compare(value, @secret)
  end

  def parse_ip(value)
    IPAddr.new(value.strip) if value.present?
  rescue IPAddr::Error
    nil
  end
end
