# frozen_string_literal: true

FactoryBot.define do
  factory :contact do
    name    { "Иван Петров" }
    email   { "ivan@example.com" }
    phone   { "+7 999 123-45-67" }
    comment { "Здравствуйте! Хочу обсудить сотрудничество по проекту." }
    status  { "received" }
  end
end
