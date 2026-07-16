# frozen_string_literal: true

require "rails_helper"

RSpec.describe "POST /api/contact", type: :request do
  let(:valid_payload) do
    { name: "Иван Петров", email: "ivan@example.com", phone: "+7 999 123-45-67",
      comment: "Здравствуйте! Хочу обсудить сотрудничество." }
  end

  def post_contact(payload)
    post "/api/contact", params: payload.to_json,
         headers: { "Content-Type" => "application/json" }
  end

  describe "успешное обращение (AI выключен → эвристика)" do
    it "возвращает 201 и данные с AI-анализом" do
      post_contact(valid_payload)

      expect(response).to have_http_status(:created)
      body = JSON.parse(response.body)
      expect(body["status"]).to eq("ok")
      expect(body.dig("data", "ai_analysis", "source")).to eq("heuristic")
      expect(body.dig("data", "status")).to eq("processed")
    end

    it "создаёт запись в БД" do
      expect { post_contact(valid_payload) }.to change(Contact, :count).by(1)
    end

    it "отправляет два письма (владельцу и пользователю)" do
      expect { post_contact(valid_payload) }
        .to change { ActionMailer::Base.deliveries.size }.by(2)
    end
  end

  describe "ошибка валидации" do
    it "возвращает 422 с деталями по полям" do
      post_contact(name: "a", email: "bad", phone: "x", comment: "hi")

      expect(response).to have_http_status(:unprocessable_content)
      body = JSON.parse(response.body)
      expect(body.dig("error", "code")).to eq("validation_error")
      expect(body.dig("error", "details")).to include("email", "phone", "comment")
    end

    it "не создаёт запись" do
      expect {
        post_contact(name: "a", email: "bad", phone: "x", comment: "hi")
      }.not_to change(Contact, :count)
    end
  end

  describe "rate limiting (rack-attack)" do
    it "возвращает 429 после превышения лимита с заголовками лимита" do
      max = AppConfig.rate_limit_max
      (max + 1).times { post_contact(valid_payload) }

      expect(response).to have_http_status(:too_many_requests)
      expect(response.headers["Retry-After"]).to be_present
      expect(response.headers["X-RateLimit-Limit"]).to eq(max.to_s)
      expect(response.headers["X-RateLimit-Remaining"]).to eq("0")
      expect(JSON.parse(response.body).dig("error", "code")).to eq("rate_limit_exceeded")
    end

    it "фиксирует срабатывание лимита в статистике" do
      (AppConfig.rate_limit_max + 1).times { post_contact(valid_payload) }
      get "/api/metrics"
      expect(JSON.parse(response.body).dig("data", "rate_limited")).to be >= 1
    end
  end
end
