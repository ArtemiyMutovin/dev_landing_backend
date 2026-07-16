# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Сервисные эндпоинты", type: :request do
  describe "GET /api/health" do
    it "возвращает 200 и статус сервиса" do
      get "/api/health"

      expect(response).to have_http_status(:ok)
      body = JSON.parse(response.body)
      expect(body.dig("data", "status")).to eq("ok")
      expect(body.dig("data", "checks", "database")).to eq("ok")
    end
  end

  describe "GET /api/metrics" do
    it "возвращает 200 и агрегированную статистику" do
      # одно обращение, чтобы статистика была ненулевой
      post "/api/contact",
           params: { name: "Иван", email: "ivan@example.com",
                     phone: "+79991234567", comment: "Тестовое обращение" }.to_json,
           headers: { "Content-Type" => "application/json" }

      get "/api/metrics"

      expect(response).to have_http_status(:ok)
      body = JSON.parse(response.body)
      expect(body.dig("data", "total")).to be >= 1
      expect(body.dig("data")).to include("by_category", "by_ai_source")
    end
  end
end
