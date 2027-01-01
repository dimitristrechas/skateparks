# frozen_string_literal: true

# Errors are reported for every visitor, with or without analytics consent, so only properties that cannot
# identify one are sent. By default the SDK adds the IP address, full URL, referrer and request parameters.
class PosthogErrorFilter
  ALLOWED_PROPERTIES = %w[
    $exception_list $exception_source $exception_level $exception_handled $exception_severity
    $controller $action $request_method $response_status_code
    $lib $lib_version $is_server $process_person_profile
  ].freeze

  EMAIL = /[^\s@<>"'(),;:=]+@[^\s@<>"'(),;:=]+\.[a-z]{2,}/i
  # Signed tokens, such as password reset tokens, can appear in routing and URL errors.
  SIGNED_TOKEN = %r{[\w+/=%-]{20,}--\h{32,}}
  QUOTED_VALUE = /(Key \([^)]*\)=)\([^)]*\)/

  class << self
    def call(event)
      return unless event[:event] == '$exception'

      properties = event[:properties].transform_keys(&:to_s).slice(*ALLOWED_PROPERTIES)
      properties['$exception_list'] = Array(properties['$exception_list']).map do |exception|
        exception.merge('value' => redact(exception['value']))
      end
      properties['$session_id'] = Current.posthog_session_id if Current.posthog_session_id

      event.merge(properties:)
    end

    private

    def redact(message)
      message.to_s.scrub
             .gsub(SIGNED_TOKEN, '[token]')
             .gsub(EMAIL, '[email]')
             .gsub(QUOTED_VALUE, '\1([value])')
    end
  end
end
