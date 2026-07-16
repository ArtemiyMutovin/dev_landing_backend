# frozen_string_literal: true

# Rate limiting через rack-attack — идиоматичное, проверенное решение вместо
# самописного лимитера.
#
# Хранилище — ФАЙЛОВЫЙ кеш (ActiveSupport::Cache::FileStore в storage/rate_limit),
# что одновременно закрывает требование ТЗ «файловое кеширование» и снимает
# проблему конкурентности (rack-attack сам обеспечивает атомарный инкремент).
class Rack::Attack
  # Отдельный файловый стор, не зависящий от Rails.cache (в dev — null_store).
  self.cache.store = ActiveSupport::Cache::FileStore.new(
    Rails.root.join("storage", "rate_limit").to_s
  )

  # Троттлинг только на приём обращений: N запросов с одного IP за окно.
  throttle("api/contact/ip",
           limit: AppConfig.rate_limit_max,
           period: AppConfig.rate_limit_window) do |request|
    request.ip if request.post? && request.path == "/api/contact"
  end

  # Ответ при превышении лимита — в едином формате API + заголовки лимита.
  self.throttled_responder = lambda do |request|
    match = request.env["rack.attack.match_data"] || {}
    now         = match[:epoch_time] || Time.now.to_i
    period      = match[:period].to_i
    limit       = match[:limit]
    retry_after = period.positive? ? (period - (now % period)) : period

    # Фиксируем срабатывание в файловой статистике.
    MetricsRepository.new.record_rate_limited

    body = {
      error: {
        code: "rate_limit_exceeded",
        message: "Слишком много запросов. Попробуйте позже."
      }
    }.to_json

    headers = {
      "Content-Type"          => "application/json",
      "Retry-After"           => retry_after.to_s,
      "X-RateLimit-Limit"     => limit.to_s,
      "X-RateLimit-Remaining" => "0"
    }

    [429, headers, [body]]
  end
end
