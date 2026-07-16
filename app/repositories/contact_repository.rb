# frozen_string_literal: true

# Репозиторий для работы с обращениями.
#
# Слой репозитория отделяет бизнес-логику (сервисы) от конкретного механизма
# хранения. Сегодня это ActiveRecord + SQLite, завтра можно заменить на другую
# БД или внешнее хранилище, не трогая сервисы.
class ContactRepository
  # Создать и сохранить обращение. Бросает Errors::ValidationError,
  # если данные не прошли валидацию.
  def create!(attributes)
    contact = Contact.new(attributes)

    unless contact.save
      raise Errors::ValidationError.new(details: format_errors(contact))
    end

    contact
  end

  # Построить (но не сохранять) — нужно, чтобы прогнать валидацию до тяжёлых
  # операций (AI, почта) и сохранить уже с результатом анализа.
  def build(attributes)
    Contact.new(attributes)
  end

  def save!(contact)
    unless contact.save
      raise Errors::ValidationError.new(details: format_errors(contact))
    end

    contact
  end

  def total_count
    Contact.count
  end

  def recent(limit = 10)
    Contact.order(created_at: :desc).limit(limit)
  end

  private

  # Превращаем ActiveModel-ошибки в структуру { поле => [сообщения] }
  def format_errors(contact)
    contact.errors.messages.transform_values { |msgs| msgs }
  end
end
