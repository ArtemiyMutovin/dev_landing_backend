# frozen_string_literal: true

# Кастомный способ доставки писем для ActionMailer.
#
# Зачем: в тестовом задании нет реального SMTP, но нужно продемонстрировать
# полный цикл отправки (письмо владельцу + копия пользователю). Этот класс
# сохраняет каждое письмо как .eml-файл в storage/mails/, что позволяет
# проверяющему открыть и прочитать письма без почтового сервера.
#
# Для реальной отправки достаточно выставить MAIL_DELIVERY=smtp в .env —
# тогда Rails использует стандартный :smtp вместо этого класса
# (см. config/initializers/mail.rb).
class FileDeliveryMethod
  attr_reader :settings

  def initialize(settings = {})
    @settings = settings
    @location = settings[:location] || Rails.root.join("storage", "mails")
  end

  def deliver!(mail)
    FileUtils.mkdir_p(@location)

    timestamp = Time.now.strftime("%Y%m%d-%H%M%S-%L")
    recipient = Array(mail.to).first.to_s.gsub(/[^\w.@-]/, "_")
    filename  = "#{timestamp}__#{recipient}.eml"
    path      = File.join(@location, filename)

    File.write(path, mail.to_s)
    Rails.logger.info("[mail] Письмо сохранено в файл: #{path} (to: #{mail.to})")

    mail
  end
end
