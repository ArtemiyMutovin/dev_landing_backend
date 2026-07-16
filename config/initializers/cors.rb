# frozen_string_literal: true

# Настройка CORS. Разрешённые источники берутся из ENV (CORS_ORIGINS).
# По умолчанию "*" — удобно для демо, но в проде укажите конкретные домены.
Rails.application.config.middleware.insert_before 0, Rack::Cors do
  allow do
    origins(*AppConfig.cors_origins)

    resource "/api/*",
      headers: :any,
      methods: %i[get post options],
      expose: %w[X-RateLimit-Limit X-RateLimit-Remaining Retry-After],
      max_age: 600
  end
end
