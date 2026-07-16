# frozen_string_literal: true

require "rails_helper"

RSpec.describe ContactMailer, type: :mailer do
  let(:contact) do
    build(:contact).tap do |c|
      c.apply_ai_analysis(
        sentiment: "positive", sentiment_score: 0.7, category: "collaboration",
        priority: "high", suggested_reply: "Здравствуйте, Иван! Спасибо за обращение.",
        source: "anthropic"
      )
    end
  end

  describe "#owner_notification" do
    subject(:mail) { described_class.owner_notification(contact) }

    it "адресовано владельцу и содержит анализ + черновик ответа" do
      expect(mail.to).to eq([AppConfig.owner_email])
      expect(mail.subject).to include("сотрудничество")
      expect(mail.body.encoded).to include("Здравствуйте, Иван! Спасибо за обращение.")
    end
  end

  describe "#user_copy" do
    subject(:mail) { described_class.user_copy(contact) }

    it "адресовано пользователю и подтверждает получение" do
      expect(mail.to).to eq([contact.email])
      expect(mail.subject).to include("получено")
    end
  end
end
