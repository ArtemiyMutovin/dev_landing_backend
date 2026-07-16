# frozen_string_literal: true

module Ai
  # Обёртка над официальным SDK Anthropic (гем `anthropic`).
  #
  # Отвечает ТОЛЬКО за транспорт: принимает system-промпт, пользовательский
  # текст и JSON-схему, а возвращает распарсенный Hash. Используются
  # **structured outputs** (output_config.format) — модель гарантированно
  # отдаёт JSON нужной схемы, без «выковыривания» JSON регуляркой.
  #
  # Бизнес-логика анализа — в Ai::CommentAnalyzer.
  class AnthropicClient
    class ApiError < StandardError; end

    def initialize(api_key: AppConfig.anthropic_api_key,
                   model: AppConfig.ai_model,
                   timeout: AppConfig.ai_timeout)
      # max_retries: 0 — у нас есть собственный graceful fallback, поэтому не
      # тратим время на ретраи SDK; при сбое сразу уходим в эвристику.
      @client = Anthropic::Client.new(api_key: api_key, timeout: timeout, max_retries: 0)
      @model = model
    end

    # Запрашивает у модели ответ по JSON-схеме и возвращает Hash.
    # Бросает ApiError при любой проблеме — вызывающий код уходит в fallback.
    def analyze_json(system:, prompt:, schema:, max_tokens: 500)
      message = @client.messages.create(
        model:         @model,
        max_tokens:    max_tokens,
        system_:       system,
        output_config: { format: { type: :json_schema, schema: schema } },
        messages:      [{ role: "user", content: prompt }]
      )

      JSON.parse(extract_text(message))
    rescue Anthropic::Errors::Error => e
      raise ApiError, "Ошибка AI API: #{e.class}: #{e.message}"
    rescue JSON::ParserError => e
      raise ApiError, "Некорректный JSON от AI: #{e.message}"
    end

    private

    # Ответ SDK: message.content — массив блоков; берём текстовый.
    def extract_text(message)
      block = message.content.find { |b| b.type.to_s == "text" }
      text = block&.text
      raise ApiError, "Пустой ответ от AI" if text.to_s.strip.empty?

      text
    end
  end
end
