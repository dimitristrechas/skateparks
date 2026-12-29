class ApplicationMailer < ActionMailer::Base
  default from: 'Skateparks <noreply@skateparks.gr>'
  layout 'mailer'

  def default_url_options
    return super if I18n.locale == I18n.default_locale

    super.merge(locale: I18n.locale)
  end
end
