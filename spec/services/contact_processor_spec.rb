# frozen_string_literal: true

require "rails_helper"

RSpec.describe ContactProcessor do
  let(:analysis) do
    { sentiment: "positive", sentiment_score: 0.6, category: "collaboration",
      priority: "high", suggested_reply: "Спасибо!", source: "heuristic" }
  end
  let(:analyzer) { instance_double(Ai::CommentAnalyzer, analyze: analysis) }
  let(:metrics)  { instance_double(MetricsRepository, record_contact: true, record_failure: true) }
  let(:mailer)   { class_double(ContactMailer) }
  let(:mail_message) { double(deliver_now: true) }

  subject(:processor) do
    described_class.new(analyzer: analyzer, metrics: metrics, mailer: mailer)
  end

  let(:valid_params) do
    { name: "Иван", email: "ivan@example.com", phone: "+7 999 123-45-67",
      comment: "Хочу обсудить проект на Rails" }
  end

  before do
    allow(mailer).to receive(:owner_notification).and_return(mail_message)
    allow(mailer).to receive(:user_copy).and_return(mail_message)
  end

  describe "успешный сценарий" do
    it "сохраняет обработанное обращение с результатом AI" do
      result = processor.call(valid_params)

      expect(result.contact).to be_persisted
      expect(result.contact.status).to eq("processed")
      expect(result.contact.category).to eq("collaboration")
      expect(result.contact.ai_source).to eq("heuristic")
    end

    it "отправляет письмо владельцу и копию пользователю" do
      expect(mailer).to receive(:owner_notification).once
      expect(mailer).to receive(:user_copy).once
      processor.call(valid_params)
    end

    it "фиксирует обращение в статистике" do
      expect(metrics).to receive(:record_contact).once
      processor.call(valid_params)
    end
  end

  describe "невалидные данные" do
    it "бросает ValidationError и не вызывает AI" do
      expect(analyzer).not_to receive(:analyze)
      expect {
        processor.call(valid_params.merge(email: "bad"))
      }.to raise_error(Errors::ValidationError)
    end

    it "фиксирует ошибку в статистике" do
      expect(metrics).to receive(:record_failure).once
      expect { processor.call(valid_params.merge(email: "bad")) }
        .to raise_error(Errors::ValidationError)
    end
  end

  describe "устойчивость к сбою почты" do
    it "не роняет запрос, если письма не отправились" do
      allow(mail_message).to receive(:deliver_now).and_raise(StandardError, "smtp down")

      result = processor.call(valid_params)
      expect(result.contact).to be_persisted
      expect(result.emails_sent).to be(false)
    end
  end
end
