# frozen_string_literal: true

require 'test_helper'

class PosthogSessionTest < ActiveSupport::TestCase
  API_KEY = 'phc_test'
  SESSION_ID = '01a23390-fbed-79f6-b3cb-d0f9a1fbb038'

  setup do
    @previous_key = ENV.fetch('POSTHOG_API_KEY', nil)
    ENV['POSTHOG_API_KEY'] = API_KEY
    freeze_time
  end

  teardown do
    ENV['POSTHOG_API_KEY'] = @previous_key
  end

  test 'tags the session of a visitor who accepted analytics' do
    assert_equal "posthog_session=#{SESSION_ID}", log_tag(session_cookie)
  end

  test 'has no tag without the cookie' do
    assert_nil log_tag(nil)
  end

  test 'has no tag when PostHog is not configured' do
    ENV['POSTHOG_API_KEY'] = ''

    assert_nil log_tag(session_cookie)
  end

  test 'ignores a session that PostHog will replace' do
    assert_nil log_tag(session_cookie(last_activity: 31.minutes.ago))
    assert_nil log_tag(session_cookie(started: 25.hours.ago))
  end

  test 'ignores ids that are not UUIDs' do
    ["#{SESSION_ID}\nforged line", 'invalid', '', nil, 1, [SESSION_ID]].each do |id|
      assert_nil log_tag(session_cookie(id:)), id.inspect
    end
  end

  test 'ignores malformed cookies' do
    [
      '', 'invalid', '{', 'null', '1', '[]', '{}', '{"$sesid":null}', '{"$sesid":"x"}', '{"$sesid":{}}',
      %({"$sesid":["x","#{SESSION_ID}",null]}), "\xFF", %({"$sesid":[1,"\xFF",1]}),
    ].each do |cookie|
      assert_nil log_tag(cookie), cookie.inspect
    end
  end

  private

  def session_cookie(id: SESSION_ID, last_activity: 1.minute.ago, started: 1.hour.ago)
    { distinct_id: 'visitor', '$sesid': [last_activity.to_i * 1000, id, started.to_i * 1000] }.to_json
  end

  def log_tag(cookie)
    headers = cookie ? { 'HTTP_COOKIE' => "ph_#{API_KEY}_posthog=#{CGI.escape(cookie)}" } : {}
    PosthogSession.log_tag(ActionDispatch::Request.new(Rack::MockRequest.env_for('/', headers)))
  end
end
