class Current < ActiveSupport::CurrentAttributes
  attribute :session, :posthog_session_id
  delegate :user, to: :session, allow_nil: true
end
