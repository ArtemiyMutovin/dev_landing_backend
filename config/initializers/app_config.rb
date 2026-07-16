# frozen_string_literal: true

# Единая точка доступа к настройкам приложения из переменных окружения.
# Использование: AppConfig.owner_email, AppConfig.ai_enabled? и т.д.
#
# Так конфигурация не размазана по коду, легко тестируется и явно
# документирует, какие ENV-переменные использует сервис.
module AppConfig
  module_function

  # ── Владелец / почта ────────────────────────────────────────
  def owner_email = ENV.fetch("OWNER_EMAIL", "owner@example.com")
  def owner_name  = ENV.fetch("OWNER_NAME", "Site Owner")
  def mail_from   = ENV.fetch("MAIL_FROM", "no-reply@example.com")
  def mail_delivery = ENV.fetch("MAIL_DELIVERY", "file") # file | smtp

  # ── AI ──────────────────────────────────────────────────────
  def anthropic_api_key = ENV["ANTHROPIC_API_KEY"].to_s.strip
  def ai_model  = ENV.fetch("AI_MODEL", "claude-haiku-4-5")
  def ai_timeout = ENV.fetch("AI_TIMEOUT", "15").to_i

  # AI активен, только если явно включён И задан ключ.
  # Иначе сервис работает на эвристическом fallback (см. Ai::HeuristicAnalyzer).
  def ai_enabled?
    ENV.fetch("AI_ENABLED", "true") == "true" && !anthropic_api_key.empty?
  end

  # ── Rate limiting ───────────────────────────────────────────
  def rate_limit_max    = ENV.fetch("RATE_LIMIT_MAX", "5").to_i
  def rate_limit_window = ENV.fetch("RATE_LIMIT_WINDOW", "60").to_i

  # ── CORS ────────────────────────────────────────────────────
  def cors_origins
    ENV.fetch("CORS_ORIGINS", "*").split(",").map(&:strip)
  end
end
