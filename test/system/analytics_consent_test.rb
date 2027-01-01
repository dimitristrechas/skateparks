require 'application_system_test_case'

class AnalyticsConsentTest < ApplicationSystemTestCase
  setup do
    @previous_key = ENV.fetch('POSTHOG_API_KEY', nil)
    ENV['POSTHOG_API_KEY'] = 'phc_test'
    Rails.configuration.x.stubs(:analytics_enabled).returns(true)

    # The SDK never loads, so calls stay in the snippet's queue and no events are sent.
    page.driver.browser.execute_cdp('Network.enable')
    page.driver.browser.execute_cdp('Network.setBlockedURLs', urls: ['*t.skateparks.gr*'])
  end

  teardown do
    ENV['POSTHOG_API_KEY'] = @previous_key
  end

  test 'posthog waits for a choice and tracks turbo navigation' do
    visit about_path

    assert_button I18n.t('cookie_consent.accept')

    config = evaluate_script('window.posthog._i[0][1]')

    assert_equal 'on_reject', config['cookieless_mode']
    assert_equal 'history_change', config['capture_pageview']
    assert_not config['opt_out_capturing_by_default']
    assert_empty queued_consent_calls
  end

  test 'accepting opts in' do
    visit about_path
    click_on I18n.t('cookie_consent.accept')

    assert_no_button I18n.t('cookie_consent.accept')
    assert_equal ['opt_in_capturing'], queued_consent_calls
  end

  test 'rejecting opts out' do
    visit about_path
    click_on I18n.t('cookie_consent.reject')

    assert_no_button I18n.t('cookie_consent.reject')
    assert_equal ['opt_out_capturing'], queued_consent_calls
  end

  test 'turbo navigation to a private page stops tracking' do
    visit about_path
    click_on I18n.t('cookie_consent.accept')

    execute_script("Turbo.visit('#{new_session_path}')")

    assert_field I18n.t('sessions.email_label')
    assert_equal 'stopSessionRecording', evaluate_script('window.posthog.at(-1)[0]')
    assert_not posthog_keeps_event?(about_path)
  end

  test 'events are filtered by url' do
    visit about_path

    assert posthog_keeps_event?(about_path)
    assert_not posthog_keeps_event?('/password_resets/token/edit')
    assert_not posthog_keeps_event?('/admin')
  end

  test 'coordinates are removed from events' do
    visit about_path

    event = evaluate_script(<<~JS)
      window.posthog._i[0][1].before_send({
        event: '$autocapture',
        properties: {
          $current_url: `${window.location.origin}/skateparks?lat=37.98&lng=23.72&distance=5`,
          $elements: [{ attr__href: '/skateparks?page=2&lng=23.72' }], count: 1
        }
      })
    JS

    assert_match(/\?lat=redacted&lng=redacted&distance=5\z/, event.dig('properties', '$current_url'))
    assert_equal '/skateparks?page=2&lng=redacted', event.dig('properties', '$elements', 0, 'attr__href')
    assert_equal 1, event.dig('properties', 'count')
  end

  test 'a search without results is reported once' do
    visit about_path
    record_captures

    turbo_visit skateparks_path(country_code: 'GR')

    assert_selector 'template[data-reported]', visible: :all
    assert_equal [['skatepark_search_empty', { 'country_code' => 'GR' }]], captures

    turbo_visit contact_path

    assert_no_selector '#distance_5', visible: :all

    page.go_back

    assert_selector '#distance_5', visible: :all
    assert_equal 1, captures.size
  end

  test 'a search with results is not reported' do
    create(:skatepark)
    visit about_path
    record_captures

    turbo_visit skateparks_path

    assert_selector '#distance_5', visible: :all
    assert_empty captures
  end

  test 'denied location is reported' do
    # ChromeDriver grants location on localhost, and the app hides the message once it sees that.
    page.driver.browser.execute_cdp('Browser.setPermission', permission: { name: 'geolocation' }, setting: 'denied')
    visit about_path
    record_captures
    turbo_visit skateparks_path

    assert_selector '#distance_5', visible: :all
    wait_for_controller 'skateparks--geolocation'
    execute_script("document.getElementById('distance_5').click()")

    assert_text I18n.t('geolocation_denied')
    assert_includes captures, ['location_permission_denied', { 'purpose' => 'distance_filter' }]
  ensure
    page.driver.browser.execute_cdp('Browser.resetPermissions')
  end

  private

  def turbo_visit(path)
    execute_script("Turbo.visit('#{path}')")

    assert_current_path path
  end

  def wait_for_controller(identifier)
    page.document.synchronize(Capybara.default_max_wait_time, errors: [Capybara::ExpectationNotMet]) do
      connected = evaluate_script(<<~JS)
        !!window.Stimulus?.getControllerForElementAndIdentifier(
          document.querySelector('[data-controller~="#{identifier}"]'), '#{identifier}'
        )
      JS
      raise Capybara::ExpectationNotMet, "#{identifier} did not connect" unless connected
    end
  end

  def record_captures
    execute_script(<<~JS)
      window.captures = [];
      window.posthog.capture = (name, properties) => window.captures.push([name, properties]);
    JS
  end

  def captures
    evaluate_script('window.captures')
  end

  def posthog_keeps_event?(path)
    evaluate_script(<<~JS)
      window.posthog._i[0][1].before_send({
        event: '$pageview', properties: { $current_url: window.location.origin + '#{path}' }
      }) !== null
    JS
  end

  def queued_consent_calls
    evaluate_script('Array.from(window.posthog, (call) => call[0])').grep(/\Aopt_(in|out)_capturing\z/)
  end
end
