if Rails.configuration.x.analytics_enabled && ENV['POSTHOG_API_KEY'].present?
  PostHog::Rails.configure do |config|
    config.auto_capture_exceptions = true
    config.capture_user_context = false
    config.use_tracing_headers = false
  end

  PostHog.init do |config|
    config.api_key = ENV.fetch('POSTHOG_API_KEY')
    config.host = 'https://eu.i.posthog.com'
    config.before_send = ->(event) { PosthogErrorFilter.call(event) }
  end

  Sidekiq.configure_server do |config|
    require 'posthog/rails/sidekiq'
    # :exhausted would only report a failing job after its last retry, about three weeks later.
    PostHog::Rails::Sidekiq.install(config, error_reporting: :all)
  end
end
