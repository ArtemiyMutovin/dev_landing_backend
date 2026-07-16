# frozen_string_literal: true

# Доменные ошибки приложения. Каждая знает свой HTTP-статус и машинный код.
# Глобальный обработчик в Api::BaseController превращает их в JSON-ответы.
module Errors
  # Базовый класс — всё, что от него наследуется, ловится одним rescue_from.
  class Error < StandardError
    def http_status = 500
    def error_code  = "internal_error"
    def details     = {}
  end

  # 422 — данные не прошли валидацию
  class ValidationError < Error
    attr_reader :details

    def initialize(message = "Проверьте правильность заполнения полей", details: {})
      super(message)
      @details = details
    end

    def http_status = 422
    def error_code  = "validation_error"
  end

  # Примечание: rate limiting (429) обрабатывается на уровне middleware
  # (rack-attack), а не доменной ошибкой — см. config/initializers/rack_attack.rb.
end
