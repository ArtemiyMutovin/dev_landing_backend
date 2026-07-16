# frozen_string_literal: true

module Api
  # GET /api/health — проверка статуса сервиса и его зависимостей.
  class HealthController < BaseController
    def show
      render_success(
        data: {
          service:   "dev-landing-backend",
          status:    "ok",
          time:      Time.now.utc.iso8601,
          checks: {
            database:  database_ok?,
            ai:        AppConfig.ai_enabled? ? "enabled" : "fallback",
            mail_mode: AppConfig.mail_delivery
          }
        }
      )
    end

    private

    def database_ok?
      ActiveRecord::Base.connection.execute("SELECT 1")
      "ok"
    rescue StandardError
      "unavailable"
    end
  end
end
