require 'application_system_test_case'

class AnalyticsConsentTest < ApplicationSystemTestCase
  setup do
    @previous_key = ENV.fetch('POSTHOG_API_KEY', nil)
    ENV['POSTHOG_API_KEY'] = 'phc_test'
    Rails.configuration.x.stubs(:analytics_enabled).returns(true)

    # The SDK never loads, so calls stay in the snippet's queue and no events are sent.
    page.driver.browser.execute_cdp('Network.enable')
    page.driver.browser.execute_cdp('Network.setBlockedURLs',
                                    urls: ['*t.skateparks.gr*', '*umami.dimitristrechas.com*'])
    page.driver.browser.execute_cdp('Page.addScriptToEvaluateOnNewDocument', source: <<~JS)
      window.umamiEvents = [];
      window.umami = { track: (name) => window.umamiEvents.push(name) };
    JS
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
    assert_equal %w[consent-banner-shown consent-accepted], umami_events
  end

  test 'rejecting opts out' do
    visit about_path
    click_on I18n.t('cookie_consent.reject')

    assert_no_button I18n.t('cookie_consent.reject')
    assert_equal ['opt_out_capturing'], queued_consent_calls
    assert_equal %w[consent-banner-shown consent-rejected], umami_events
  end

  test 'ignoring the banner reports it once across turbo visits' do
    visit about_path

    assert_button I18n.t('cookie_consent.accept')

    execute_script("Turbo.visit('#{contact_path}')")

    assert_current_path contact_path
    assert_button I18n.t('cookie_consent.accept')
    assert_equal %w[consent-banner-shown], umami_events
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
    assert umami_keeps_event?(about_path)
    assert_not umami_keeps_event?('/admin')
  end

  private

  def umami_events
    evaluate_script('window.umamiEvents')
  end

  def umami_keeps_event?(path)
    evaluate_script("window.filterUmamiPayload('event', { url: '#{path}' }) !== null")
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
