# frozen_string_literal: true

require "rails_helper"

RSpec.describe Ai::CommentAnalyzer do
  subject(:analyzer) { described_class.new }

  let(:endpoint) { "https://api.anthropic.com/v1/messages" }
  let(:args) { { name: "Иван", email: "ivan@example.com", comment: "Классный проект, хочу сотрудничать!" } }

  def anthropic_response(text)
    {
      id: "msg_test", type: "message", role: "assistant", model: "claude-haiku-4-5",
      content: [{ type: "text", text: text }],
      stop_reason: "end_turn", stop_sequence: nil,
      usage: { input_tokens: 10, output_tokens: 20 }
    }.to_json
  end

  context "когда AI включён и отвечает корректным JSON" do
    before do
      allow(AppConfig).to receive(:ai_enabled?).and_return(true)
      allow(AppConfig).to receive(:anthropic_api_key).and_return("sk-test")

      json = { sentiment: "positive", sentiment_score: 0.7, category: "collaboration",
               priority: "high", suggested_reply: "Здравствуйте, Иван! Спасибо." }.to_json
      stub_request(:post, endpoint).to_return(
        status: 200, body: anthropic_response(json),
        headers: { "Content-Type" => "application/json" }
      )
    end

    it "возвращает результат AI с source=anthropic" do
      result = analyzer.analyze(**args)
      expect(result[:source]).to eq("anthropic")
      expect(result[:sentiment]).to eq("positive")
      expect(result[:category]).to eq("collaboration")
    end

    it "приводит недопустимые значения к безопасным дефолтам" do
      json = { sentiment: " WEIRD", sentiment_score: "abc", category: "unknown",
               priority: "urgent", suggested_reply: "" }.to_json
      stub_request(:post, endpoint).to_return(
        status: 200, body: anthropic_response(json),
        headers: { "Content-Type" => "application/json" }
      )

      result = analyzer.analyze(**args)
      expect(result[:sentiment]).to eq("neutral")
      expect(result[:category]).to eq("other")
      expect(result[:priority]).to eq("medium")
      expect(result[:sentiment_score]).to eq(0.0)
      expect(result[:suggested_reply]).not_to be_empty
    end
  end

  context "graceful fallback" do
    it "уходит в эвристику, если AI вернул ошибку" do
      allow(AppConfig).to receive(:ai_enabled?).and_return(true)
      allow(AppConfig).to receive(:anthropic_api_key).and_return("sk-test")
      stub_request(:post, endpoint).to_return(status: 500, body: "error")

      result = analyzer.analyze(**args)
      expect(result[:source]).to eq("heuristic")
    end

    it "не обращается к AI, если он выключен" do
      allow(AppConfig).to receive(:ai_enabled?).and_return(false)

      result = analyzer.analyze(**args)
      expect(result[:source]).to eq("heuristic")
      expect(a_request(:post, endpoint)).not_to have_been_made
    end
  end
end
