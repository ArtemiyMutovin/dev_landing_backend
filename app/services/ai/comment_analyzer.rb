# frozen_string_literal: true

module Ai
  # Анализирует комментарий из обращения с помощью AI (Anthropic Claude).
  #
  # За один запрос модель выполняет сразу ТРИ задачи из списка ТЗ:
  #   1. анализ тональности (sentiment)
  #   2. классификация типа обращения (category)
  #   3. генерацию черновика ответа (suggested_reply)
  # плюс оценку приоритета — это экономит токены и время.
  #
  # Формат ответа гарантируется structured outputs (JSON-схема ниже), а не
  # инструкцией в промпте — модель физически не может вернуть «не тот» JSON.
  #
  # Graceful fallback: если AI выключен, недоступен или вернул мусор —
  # используется Ai::HeuristicAnalyzer, и сервис продолжает работать.
  class CommentAnalyzer
    SYSTEM_PROMPT = <<~PROMPT
      Ты — ассистент разработчика, который разбирает обращения из формы обратной
      связи на его лендинге. Проанализируй обращение и заполни поля результата.

      Категории:
      - job_offer: предложение работы/вакансия
      - collaboration: предложение о сотрудничестве/проекте/заказе
      - question: вопрос по услугам, стеку, условиям
      - feedback: отзыв, благодарность, замечание
      - spam: реклама, нерелевантные рассылки
      - other: всё остальное

      sentiment_score — число от -1.0 (крайне негативно) до 1.0 (крайне позитивно).
      suggested_reply — вежливый черновик ответа на русском, 1–3 предложения,
      с обращением по имени.
    PROMPT

    # JSON-схема для structured outputs: enum-поля исключают недопустимые значения.
    RESPONSE_SCHEMA = {
      type: "object",
      additionalProperties: false,
      required: %w[sentiment sentiment_score category priority suggested_reply],
      properties: {
        sentiment:       { type: "string", enum: Contact::SENTIMENTS },
        sentiment_score: { type: "number" },
        category:        { type: "string", enum: Contact::CATEGORIES },
        priority:        { type: "string", enum: Contact::PRIORITIES },
        suggested_reply: { type: "string" }
      }
    }.freeze

    def initialize(client: nil, heuristic: HeuristicAnalyzer.new)
      @client = client
      @heuristic = heuristic
    end

    # name:, email:, comment: -> Hash с результатом анализа
    def analyze(name:, email:, comment:)
      return heuristic_result(name, comment) unless AppConfig.ai_enabled?

      data = client.analyze_json(
        system: SYSTEM_PROMPT,
        prompt: build_prompt(name: name, email: email, comment: comment),
        schema: RESPONSE_SCHEMA,
        max_tokens: 500
      )

      normalize(data)
    rescue StandardError => e
      # Любая проблема с AI → лог + fallback. Запрос НЕ падает.
      Rails.logger.warn("[AI] Fallback на эвристику: #{e.class}: #{e.message}")
      heuristic_result(name, comment)
    end

    private

    def client
      @client ||= AnthropicClient.new
    end

    def heuristic_result(name, comment)
      @heuristic.analyze(name: name, comment: comment)
    end

    def build_prompt(name:, email:, comment:)
      <<~TEXT
        Имя: #{name}
        Email: #{email}
        Комментарий: #{comment}
      TEXT
    end

    # Приводим значения к безопасным дефолтам (defense in depth — на случай,
    # если модель когда-то вернёт значение вне enum).
    def normalize(data)
      {
        sentiment:       coerce(data["sentiment"], Contact::SENTIMENTS, "neutral"),
        sentiment_score: coerce_score(data["sentiment_score"]),
        category:        coerce(data["category"], Contact::CATEGORIES, "other"),
        priority:        coerce(data["priority"], Contact::PRIORITIES, "medium"),
        suggested_reply: data["suggested_reply"].to_s.strip.presence || default_reply,
        source:          "anthropic"
      }
    end

    def coerce(value, allowed, default)
      allowed.include?(value) ? value : default
    end

    def coerce_score(value)
      Float(value).clamp(-1.0, 1.0).round(2)
    rescue ArgumentError, TypeError
      0.0
    end

    def default_reply
      "Спасибо за ваше обращение! Я отвечу в ближайшее время."
    end
  end
end
