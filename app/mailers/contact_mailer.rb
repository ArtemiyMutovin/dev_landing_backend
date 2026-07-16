# frozen_string_literal: true

# Письма по обращению из формы обратной связи.
#
#   owner_notification — уведомление владельцу сайта (с результатом AI-анализа
#                        и готовым черновиком ответа)
#   user_copy          — копия/подтверждение пользователю
class ContactMailer < ApplicationMailer
  CATEGORY_NAMES = {
    "job_offer"     => "предложение работы",
    "collaboration" => "сотрудничество",
    "question"      => "вопрос",
    "feedback"      => "отзыв",
    "spam"          => "спам",
    "other"         => "прочее"
  }.freeze

  # Письмо владельцу сайта
  def owner_notification(contact)
    @contact = contact
    @category_human = CATEGORY_NAMES.fetch(contact.category, "обращение")
    subject = "Новое обращение (#{@category_human}, приоритет: #{contact.priority || "—"})"

    mail(to: AppConfig.owner_email, subject: subject)
  end

  # Копия письма пользователю — подтверждение, что обращение принято
  def user_copy(contact)
    @contact = contact

    mail(to: contact.email, subject: "Ваше обращение получено — спасибо!")
  end
end
