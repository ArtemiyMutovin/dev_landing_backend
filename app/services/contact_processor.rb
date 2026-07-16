# frozen_string_literal: true

# Оркестратор бизнес-логики обработки обращения.
#
# Реализует полный цикл из ТЗ:
#   валидация → бизнес-логика → AI → отправка писем → ответ
#
# Контроллер остаётся тонким: он только принимает запрос, вызывает процессор
# и рендерит результат. Все зависимости внедряются через конструктор — это
# делает класс легко тестируемым (можно подменить анализатор/почту/репозиторий).
class ContactProcessor
  # Результат обработки: сам контакт + флаг, удалось ли отправить письма.
  Result = Struct.new(:contact, :emails_sent, keyword_init: true)

  def initialize(repository: ContactRepository.new,
                 analyzer: Ai::CommentAnalyzer.new,
                 metrics: MetricsRepository.new,
                 mailer: ContactMailer)
    @repository = repository
    @analyzer = analyzer
    @metrics = metrics
    @mailer = mailer
  end

  # attributes — санитизированные поля формы + метаданные запроса (ip, user_agent).
  # Возвращает Result. Бросает Errors::ValidationError при некорректных данных.
  def call(attributes)
    contact = @repository.build(attributes)

    # 1. Валидация ДО тяжёлых операций (AI, почта) — не тратим ресурсы на мусор.
    raise Errors::ValidationError.new(details: validation_details(contact)) unless contact.valid?

    # 2. AI-анализ (с graceful fallback внутри анализатора).
    analysis = @analyzer.analyze(
      name:    contact.name,
      email:   contact.email,
      comment: contact.comment
    )
    contact.apply_ai_analysis(analysis)
    contact.status = "processed"

    # 3. Сохраняем обращение с результатом анализа.
    @repository.save!(contact)

    # 4. Отправляем письма (владельцу + копия пользователю).
    emails_sent = deliver_emails(contact)

    # 5. Обновляем файловую статистику.
    @metrics.record_contact(contact)

    Result.new(contact: contact, emails_sent: emails_sent)
  rescue Errors::ValidationError
    @metrics.record_failure
    raise
  end

  private

  def validation_details(contact)
    contact.errors.messages
  end

  # Ошибка почты не должна ронять весь запрос: обращение уже сохранено и
  # проанализировано. Логируем и возвращаем false, но отдаём успешный ответ.
  def deliver_emails(contact)
    @mailer.owner_notification(contact).deliver_now
    @mailer.user_copy(contact).deliver_now
    true
  rescue StandardError => e
    Rails.logger.error("[ContactProcessor] Не удалось отправить письма: #{e.class}: #{e.message}")
    false
  end
end
