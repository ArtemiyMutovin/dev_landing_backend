# frozen_string_literal: true

require Rails.root.join("lib", "file_delivery_method")

# Настраиваем ActionMailer напрямую (в инициализаторе config.action_mailer.*
# применился бы уже после railtie ActionMailer, т.е. слишком поздно).
ActiveSupport.on_load(:action_mailer) do
  # Регистрируем кастомный способ доставки :file (пишет .eml в storage/mails)
  add_delivery_method :file, FileDeliveryMethod,
    location: Rails.root.join("storage", "mails")

  self.default_options = { from: AppConfig.mail_from }

  if Rails.env.test?
    # В тестах используем :test — письма копятся в ActionMailer::Base.deliveries
    self.delivery_method = :test
  elsif AppConfig.mail_delivery == "smtp"
    self.delivery_method = :smtp
    self.smtp_settings = {
      address:              ENV.fetch("SMTP_ADDRESS", "localhost"),
      port:                 ENV.fetch("SMTP_PORT", "587").to_i,
      user_name:            ENV["SMTP_USER_NAME"],
      password:             ENV["SMTP_PASSWORD"],
      domain:               ENV.fetch("SMTP_DOMAIN", "example.com"),
      authentication:       :plain,
      enable_starttls_auto: true
    }
  else
    # Демо-режим без реального SMTP
    self.delivery_method = :file
  end
end
