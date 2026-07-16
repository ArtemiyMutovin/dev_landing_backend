# frozen_string_literal: true

module Api
  # Базовый контроллер API. Здесь живёт ЕДИНЫЙ глобальный обработчик ошибок:
  # любое исключение превращается в аккуратный JSON-ответ с корректным
  # HTTP-статусом. Контроллеры-наследники не дублируют обработку ошибок.
  class BaseController < ActionController::API
    # Порядок важен: rescue_from матчит снизу вверх (более специфичные — ниже).
    rescue_from StandardError,             with: :handle_internal_error
    rescue_from Errors::Error,             with: :handle_domain_error
    rescue_from ActionController::ParameterMissing, with: :handle_parameter_missing

    # Добавляем данные запроса в payload для lograge (лог в log/requests.log).
    def append_info_to_payload(payload)
      super
      payload[:remote_ip]  = request.remote_ip
      payload[:request_id] = request.request_id
      payload[:user_agent] = request.user_agent
    end

    private

    # Доменные ошибки (например, валидация) знают свой статус и код.
    def handle_domain_error(error)
      render_error(
        code:    error.error_code,
        message: error.message,
        status:  error.http_status,
        details: error.details
      )
    end

    def handle_parameter_missing(error)
      render_error(
        code:    "parameter_missing",
        message: "Отсутствует обязательный параметр: #{error.param}",
        status:  400
      )
    end

    # Непредвиденные ошибки: не раскрываем стек наружу, но логируем.
    def handle_internal_error(error)
      Rails.logger.error("[API] #{error.class}: #{error.message}\n#{error.backtrace&.first(10)&.join("\n")}")

      render_error(
        code:    "internal_error",
        message: "Внутренняя ошибка сервера",
        status:  500
      )
    end

    # Единый формат ошибки для всего API.
    def render_error(code:, message:, status:, details: {})
      body = { error: { code: code, message: message } }
      body[:error][:details] = details if details.present?

      render json: body, status: status
    end

    # Единый формат успешного ответа.
    def render_success(data:, message: nil, status: :ok)
      body = { status: "ok" }
      body[:message] = message if message
      body[:data] = data
      render json: body, status: status
    end
  end
end
