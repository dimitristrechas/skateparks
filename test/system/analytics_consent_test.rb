require 'application_system_test_case'

class AnalyticsConsentTest < ApplicationSystemTestCase
  setup do
    @previous_key = ENV.fetch('POSTHOG_API_KEY', nil)
    ENV['POSTHOG_API_KEY'] = 'phc_test'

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

  private

  def queued_consent_calls
    evaluate_script('Array.from(window.posthog, (call) => call[0])').grep(/\Aopt_(in|out)_capturing\z/)
  end
end
