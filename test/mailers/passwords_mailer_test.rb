require 'test_helper'

class PasswordsMailerTest < ActionMailer::TestCase
  def test_reset_is_sent_from_the_site_to_the_user
    user = create(:user)
    email = PasswordsMailer.reset(user)

    assert_equal ['noreply@skateparks.gr'], email.from
    assert_equal [user.email_address], email.to
    assert_equal I18n.t('passwords_mailer.subject'), email.subject
  end

  def test_reset_links_to_the_reset_page_in_both_formats
    email = PasswordsMailer.reset(create(:user))

    [email.html_part, email.text_part].each do |part|
      assert_match %r{http://example\.com/password_resets/[^/\s"]+/edit}, part.body.to_s
    end
  end

  def test_reset_link_omits_the_default_locale
    email = PasswordsMailer.reset(create(:user))

    assert_no_match(/locale=/, email.text_part.body.to_s)
  end

  def test_reset_link_keeps_a_non_default_locale
    email = I18n.with_locale(:el) { PasswordsMailer.reset(create(:user)).message }

    [email.html_part, email.text_part].each do |part|
      assert_match %r{/password_resets/[^/\s"]+/edit\?locale=el}, part.body.to_s
    end
  end
end
