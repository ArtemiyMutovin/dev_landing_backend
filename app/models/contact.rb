# frozen_string_literal: true

# Обращение из формы обратной связи.
#
# Модель отвечает за валидацию и санитизацию пользовательского ввода —
# это первый рубеж безопасности перед тем, как данные попадут в бизнес-логику,
# AI и письма.
class Contact < ApplicationRecord
  # Допустимые значения (используются AI-анализатором и в валидациях)
  SENTIMENTS = %w[positive neutral negative].freeze
  CATEGORIES = %w[job_offer collaboration question feedback spam other].freeze
  PRIORITIES = %w[low medium high].freeze
  AI_SOURCES = %w[pending anthropic heuristic].freeze
  STATUSES   = %w[received processed failed].freeze

  # Телефон: +, цифры, пробелы, скобки, дефисы; 7–20 значащих символов
  PHONE_FORMAT = /\A\+?[\d\s().-]{7,20}\z/
  EMAIL_FORMAT = URI::MailTo::EMAIL_REGEXP

  # ── Санитизация до валидации ────────────────────────────────
  before_validation :sanitize_input

  # ── Валидация входных данных ────────────────────────────────
  validates :name,    presence: true, length: { minimum: 2, maximum: 100 }
  validates :email,   presence: true, format: { with: EMAIL_FORMAT }, length: { maximum: 255 }
  validates :phone,   presence: true, format: { with: PHONE_FORMAT }
  validates :comment, presence: true, length: { minimum: 5, maximum: 2000 }

  # Значения, которыми управляет система (не пользователь), но проверяем на всякий
  validates :sentiment, inclusion: { in: SENTIMENTS }, allow_nil: true
  validates :category,  inclusion: { in: CATEGORIES }, allow_nil: true
  validates :priority,  inclusion: { in: PRIORITIES }, allow_nil: true
  validates :status,    inclusion: { in: STATUSES }
  validates :ai_source, inclusion: { in: AI_SOURCES }

  # Записать результат AI-анализа (см. Ai::CommentAnalyzer / Ai::HeuristicAnalyzer)
  def apply_ai_analysis(analysis)
    assign_attributes(
      sentiment:       analysis[:sentiment],
      sentiment_score: analysis[:sentiment_score],
      category:        analysis[:category],
      priority:        analysis[:priority],
      suggested_reply: analysis[:suggested_reply],
      ai_source:       analysis[:source]
    )
  end

  # Компактное представление для JSON-ответа API
  def to_api_hash
    {
      id:         id,
      name:       name,
      email:      email,
      phone:      phone,
      comment:    comment,
      status:     status,
      created_at: created_at&.iso8601,
      ai_analysis: {
        sentiment:       sentiment,
        sentiment_score: sentiment_score,
        category:        category,
        priority:        priority,
        suggested_reply: suggested_reply,
        source:          ai_source
      }
    }
  end

  private

  # Убираем управляющие символы и лишние пробелы. Это снижает риск
  # инъекций в письма/логи и нормализует данные.
  def sanitize_input
    self.name    = clean(name)
    self.email   = clean(email)&.downcase
    self.phone   = clean(phone)
    self.comment = clean(comment)
  end

  def clean(value)
    return value unless value.is_a?(String)

    # Удаляем управляющие символы (кроме \n и \t), затем обрезаем пробелы.
    value.gsub(/[^\P{Cc}\n\t]/u, "").strip
  end
end
