# frozen_string_literal: true

module Ai
  # Локальный анализатор без обращения к внешним сервисам.
  #
  # Роль: graceful fallback. Если AI-провайдер недоступен (нет ключа, таймаут,
  # ошибка сети/квоты) — сервис не падает, а отдаёт разумный результат на
  # основе простых правил: словари тональности, ключевые слова для категорий,
  # эвристика приоритета. Так «полный цикл» запроса всегда завершается.
  class HeuristicAnalyzer
    # Только одиночные токены (без пробелов!) — %w[] разбивает строку по
    # пробелам, а короткое «не» из фразы «не работает» матчило бы подстроку
    # в любом слове (напр. «контейНЕра»).
    NEGATIVE_WORDS = %w[
      плохо ужасно отвратительно разочарован недоволен жалоба проблема ошибка
      сломан отстой bad terrible awful broken issue problem complaint
      disappointed angry ненавижу обман
    ].freeze

    POSITIVE_WORDS = %w[
      отлично супер спасибо благодарю круто нравится восторг прекрасно замечательно
      здорово great awesome thanks thank excellent love perfect nice cool amazing
      интересно сотрудничество
    ].freeze

    # Порядок важен: более специфичные категории проверяются первыми.
    # Ключевые слова подобраны так, чтобы не пересекаться со словоформами
    # других категорий (например, без bare «работа», чтобы не ловить «не работает»).
    # Только одиночные токены (без пробелов!) — %w[] разбивает строку по
    # пробелам, а короткие предлоги вроде «в» матчили бы почти любой текст.
    # Порядок важен: специфичные категории проверяются первыми.
    CATEGORY_KEYWORDS = {
      "spam"          => %w[казино крипта заработок seo продвижение раскрутка ставки casino crypto viagra кредит],
      "job_offer"     => %w[ваканси оффер offer vacancy трудоустройств зарплат резюме],
      "collaboration" => %w[сотрудничеств partnership collaborate совместн заказ фриланс freelance подряд аутсорс],
      "feedback"      => %w[отзыв замечание благодар ужасно отлично супер сломан],
      "question"      => %w[вопрос подскажите сколько]
    }.freeze

    # Возвращает хэш в том же формате, что и CommentAnalyzer через AI.
    def analyze(name:, comment:, **)
      text = "#{comment}".downcase

      sentiment, score = detect_sentiment(text)
      category = detect_category(text)
      priority = detect_priority(sentiment, category)

      {
        sentiment:       sentiment,
        sentiment_score: score,
        category:        category,
        priority:        priority,
        suggested_reply: build_reply(name, category),
        source:          "heuristic"
      }
    end

    private

    def detect_sentiment(text)
      neg = count_hits(text, NEGATIVE_WORDS)
      pos = count_hits(text, POSITIVE_WORDS)

      if neg > pos
        ["negative", (-0.3 - 0.15 * neg).clamp(-1.0, -0.1).round(2)]
      elsif pos > neg
        ["positive", (0.3 + 0.15 * pos).clamp(0.1, 1.0).round(2)]
      else
        ["neutral", 0.0]
      end
    end

    def detect_category(text)
      CATEGORY_KEYWORDS.each do |category, words|
        return category if count_hits(text, words).positive?
      end
      # Есть знак вопроса, но не подошло под ключевые слова — вероятно вопрос
      return "question" if text.include?("?")

      "other"
    end

    def detect_priority(sentiment, category)
      return "high" if sentiment == "negative"
      return "high" if %w[job_offer collaboration].include?(category)
      return "low"  if category == "spam"

      "medium"
    end

    def count_hits(text, words)
      words.count { |w| text.include?(w) }
    end

    def build_reply(name, category)
      greeting = name.to_s.strip.empty? ? "Здравствуйте!" : "Здравствуйте, #{name}!"

      body =
        case category
        when "job_offer"
          "Спасибо за интерес к сотрудничеству и предложение о работе — я изучу детали и свяжусь с вами в ближайшее время."
        when "collaboration"
          "Благодарю за предложение о совместной работе! Расскажите, пожалуйста, подробнее о проекте — и мы обсудим детали."
        when "spam"
          "Спасибо за сообщение."
        else
          "Спасибо за ваше обращение! Я получил ваше сообщение и отвечу в ближайшее время."
        end

      "#{greeting} #{body}"
    end
  end
end
