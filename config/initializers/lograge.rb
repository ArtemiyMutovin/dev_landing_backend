# frozen_string_literal: true

# Структурированное логирование запросов через lograge — по одной JSON-строке
# на запрос, в отдельный файл log/requests.log (не смешивается с общим логом).
Rails.application.configure do
  config.lograge.enabled = true

  # Формат — JSON (удобно парсить jq / отправлять в системы сбора логов).
  config.lograge.formatter = Lograge::Formatters::Json.new

  # Отдельный файл только для журнала запросов.
  config.lograge.logger = ActiveSupport::Logger.new(Rails.root.join("log", "requests.log"))

  # Не дублируем в общий Rails-лог (в requests.log — только запросы).
  config.lograge.keep_original_rails_log = true

  # Дополнительные поля к стандартным (method, path, status, duration).
  config.lograge.custom_options = lambda do |event|
    {
      time:       Time.now.utc.iso8601(3),
      ip:         event.payload[:remote_ip],
      request_id: event.payload[:request_id],
      user_agent: event.payload[:user_agent],
      params:     event.payload[:params]&.except("controller", "action")
    }
  end
end
