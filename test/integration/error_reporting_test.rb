require 'test_helper'
require 'posthog/rails/sidekiq'

class ErrorReportingTest < ActionDispatch::IntegrationTest
  SESSION_ID = '01a23390-fbed-79f6-b3cb-d0f9a1fbb038'.freeze

  setup do
    @previous_key = ENV.fetch('POSTHOG_API_KEY', nil)
    ENV['POSTHOG_API_KEY'] = 'phc_test'
    @previous_client = PostHog.client
    @events = []
    PostHog::Rails.config.stubs(auto_capture_exceptions: true, capture_user_context: false, use_tracing_headers: false)
    PostHog.init(
      api_key: 'phc_test', test_mode: true,
      before_send: ->(event) { PosthogErrorFilter.call(event).tap { |filtered| @events << filtered } }
    )
  end

  teardown do
    PostHog.client = @previous_client
    ENV['POSTHOG_API_KEY'] = @previous_key
  end

  test 'a failed request is reported once without personal data' do
    fail_request

    assert_equal 1, @events.size
    properties = @events.first[:properties]

    assert_equal %w[skateparks index], properties.values_at('$controller', '$action')
    assert_equal 'boom', properties.dig('$exception_list', 0, 'value')
    assert_empty properties.keys & %w[$ip $current_url $request_params $session_id]
    assert_not properties['$process_person_profile']
  end

  test 'a failed request is linked to the session of a visitor who accepted analytics' do
    now = Time.current.to_i * 1000
    cookies['ph_phc_test_posthog'] = { '$sesid': [now, SESSION_ID, now] }.to_json

    fail_request

    assert_equal SESSION_ID, @events.first[:properties]['$session_id']
  end

  test 'a missing skatepark is not reported' do
    get '/skateparks/0'

    assert_response :not_found
    assert_empty @events
  end

  test 'a failed job is reported' do
    config = Sidekiq::Config.new
    PostHog::Rails::Sidekiq.install(config, error_reporting: :all)

    config.handle_exception(RuntimeError.new('boom'), { job: { 'class' => 'SitemapWorker' } })

    assert_equal(['sidekiq.error_handler'], @events.map { |event| event[:properties]['$exception_source'] })
  end

  private

  def fail_request
    SkateparksController.any_instance.stubs(:index).raises(RuntimeError, 'boom')
    begin
      get skateparks_path(lat: '37.98', lng: '23.72')
    rescue RuntimeError
      nil
    end
  end
end
