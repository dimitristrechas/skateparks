# frozen_string_literal: true

# With `cookieless_mode: "on_reject"`, posthog-js writes this cookie only after the visitor accepts analytics
# and removes it when they reject, so its presence is the consent check.
class PosthogSession
  IDLE_TIMEOUT = 30.minutes
  MAX_LENGTH = 24.hours
  ID_FORMAT = /\A\h{8}-\h{4}-\h{4}-\h{4}-\h{12}\z/

  class << self
    def log_tag(request)
      id = current_id(request)
      "posthog_session=#{id}" if id
    end

    def current_id(request)
      api_key = ENV['POSTHOG_API_KEY'].presence
      cookie = request.cookies["ph_#{api_key}_posthog"] if api_key
      return if cookie.blank?

      last_activity, id, started = JSON.parse(cookie)['$sesid']
      id if ID_FORMAT.match?(id) && within?(IDLE_TIMEOUT, last_activity) && within?(MAX_LENGTH, started)
    rescue StandardError
      # The visitor controls this cookie, and an error in a log tag would fail the whole request.
      nil
    end

    private

    # posthog-js starts a new session past these limits, but only after the page loads.
    def within?(limit, milliseconds)
      milliseconds.is_a?(Integer) && milliseconds >= limit.ago.to_i * 1000
    end
  end
end
