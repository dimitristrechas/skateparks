require 'test_helper'

class ApplicationMailerTest < ActionMailer::TestCase
  def test_sets_default_from_address
    assert_equal 'Skateparks <noreply@skateparks.gr>', ApplicationMailer.default[:from]
  end

  def test_uses_mailer_layout
    assert_equal 'mailer', ApplicationMailer._layout
  end
end
