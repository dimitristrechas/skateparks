require 'test_helper'

class AnalyticsHelperTest < ActionView::TestCase
  tests AnalyticsHelper

  def setup
    Rails.configuration.x.stubs(:analytics_enabled).returns(true)
  end

  def test_enabled_on_public_paths
    %w[/ /about /skateparks/31-voula /sessions-guide].each do |path|
      stubs(:request).returns(stub(path: path))

      with_posthog_key('phc_test') do
        assert_predicate self, :analytics_enabled?, path
        assert_predicate self, :cookie_consent_enabled?, path
      end
    end
  end

  def test_disabled_on_private_paths
    %w[/admin /admin/users /session/new /password_resets/token/edit /account/profile].each do |path|
      stubs(:request).returns(stub(path: path))

      with_posthog_key('phc_test') do
        assert_not analytics_enabled?, path
        assert_not cookie_consent_enabled?, path
      end
    end
  end

  def test_disabled_outside_production
    Rails.configuration.x.stubs(:analytics_enabled).returns(false)
    stubs(:request).returns(stub(path: '/about'))

    with_posthog_key('phc_test') do
      assert_not analytics_enabled?
      assert_not cookie_consent_enabled?
    end
  end

  def test_cookie_consent_disabled_without_posthog_key
    stubs(:request).returns(stub(path: '/about'))

    with_posthog_key(nil) do
      assert_predicate self, :analytics_enabled?
      assert_not cookie_consent_enabled?
    end
  end

  def test_event_tag_carries_present_properties
    stubs(:request).returns(stub(path: '/skateparks'))

    with_posthog_key('phc_test') do
      tag = Nokogiri::HTML5.fragment(analytics_event_tag('search', country_code: 'GR', city_id: nil)).at('template')

      assert_equal 'event', tag['data-posthog-target']
      assert_equal 'search', tag['data-event-name']
      assert_equal({ 'country_code' => 'GR' }, JSON.parse(tag['data-event-properties']))
    end
  end

  def test_event_tag_absent_when_analytics_is_off
    stubs(:request).returns(stub(path: '/admin'))

    with_posthog_key('phc_test') { assert_nil analytics_event_tag('search') }
  end

  private

  def with_posthog_key(value)
    previous = ENV.fetch('POSTHOG_API_KEY', nil)
    if value.present?
      ENV['POSTHOG_API_KEY'] = value
    else
      ENV.delete('POSTHOG_API_KEY')
    end
    yield
  ensure
    if previous.present?
      ENV['POSTHOG_API_KEY'] = previous
    else
      ENV.delete('POSTHOG_API_KEY')
    end
  end
end
