require 'test_helper'
require Rails.root.join('lib/middleware/cloudflare_client_ip')

class CloudflareClientIpTest < ActiveSupport::TestCase
  SECRET = 'test-origin-secret'.freeze
  VISITOR = '203.0.113.7'.freeze
  EDGE = '172.68.10.20'.freeze

  def test_uses_the_visitor_ip_when_traefik_replaces_forwarded_for
    assert_equal VISITOR, remote_ip(forwarded_for: EDGE, connecting_ip: VISITOR, secret: SECRET)
  end

  def test_uses_the_visitor_ip_when_traefik_keeps_forwarded_for
    forwarded_for = "198.51.100.1, #{VISITOR}, #{EDGE}"

    assert_equal VISITOR, remote_ip(forwarded_for:, connecting_ip: VISITOR, secret: SECRET)
  end

  def test_supports_ipv6
    assert_equal '2001:db8::7', remote_ip(forwarded_for: EDGE, connecting_ip: '2001:db8::7', secret: SECRET)
  end

  def test_ignores_the_visitor_ip_without_the_secret
    assert_equal EDGE, remote_ip(forwarded_for: EDGE, connecting_ip: VISITOR)
  end

  def test_ignores_the_visitor_ip_with_a_wrong_secret
    assert_equal EDGE, remote_ip(forwarded_for: EDGE, connecting_ip: VISITOR, secret: 'wrong')
  end

  def test_trusts_nothing_when_no_secret_is_configured
    [nil, ''].each do |configured|
      [nil, '', SECRET].each do |secret|
        assert_equal EDGE, remote_ip(forwarded_for: EDGE, connecting_ip: VISITOR, secret:, configured:)
      end
    end
  end

  def test_ignores_an_invalid_connecting_ip
    assert_equal EDGE, remote_ip(forwarded_for: EDGE, connecting_ip: 'invalid', secret: SECRET)
  end

  def test_ignores_a_missing_connecting_ip
    assert_equal EDGE, remote_ip(forwarded_for: EDGE, secret: SECRET)
  end

  def test_hides_the_secret_from_the_app
    [SECRET, 'wrong'].each do |secret|
      assert_not_includes call(forwarded_for: EDGE, secret:), 'HTTP_X_ORIGIN_AUTH'
    end
  end

  private

  def remote_ip(...)
    ActionDispatch::Request.new(call(...)).remote_ip
  end

  def call(forwarded_for:, connecting_ip: nil, secret: nil, configured: SECRET)
    env = Rack::MockRequest.env_for('/', {
      'REMOTE_ADDR' => '10.0.1.5',
      'HTTP_X_FORWARDED_FOR' => forwarded_for,
      'HTTP_CF_CONNECTING_IP' => connecting_ip,
      'HTTP_X_ORIGIN_AUTH' => secret,
    }.compact)
    app = ActionDispatch::RemoteIp.new(->(_env) { [200, {}, []] })
    CloudflareClientIp.new(app, configured).call(env)
    env
  end
end
