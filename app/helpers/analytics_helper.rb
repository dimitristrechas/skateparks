module AnalyticsHelper
  PRIVATE_PATHS = %w[/admin /session /password_resets /account].freeze

  def analytics_enabled?
    Rails.configuration.x.analytics_enabled && !private_analytics_path?(request.path)
  end

  def cookie_consent_enabled?
    analytics_enabled? && ENV['POSTHOG_API_KEY'].present?
  end

  private

  def private_analytics_path?(path)
    PRIVATE_PATHS.any? { |prefix| path == prefix || path.start_with?("#{prefix}/") }
  end
end
