module AnalyticsHelper
  PRIVATE_PATHS = %w[/admin /session /password_resets /account].freeze

  def analytics_enabled?
    Rails.configuration.x.analytics_enabled && !private_analytics_path?(request.path)
  end

  def cookie_consent_enabled?
    analytics_enabled? && ENV['POSTHOG_API_KEY'].present?
  end

  # Reported by posthog_controller.js when the element appears on the page.
  def analytics_event_tag(name, **properties)
    return unless cookie_consent_enabled?

    tag.template(data: { posthog_target: 'event', event_name: name, event_properties: properties.compact.to_json })
  end

  private

  def private_analytics_path?(path)
    PRIVATE_PATHS.any? { |prefix| path == prefix || path.start_with?("#{prefix}/") }
  end
end
