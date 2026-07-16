# frozen_string_literal: true

require "rails_helper"

RSpec.describe Ai::HeuristicAnalyzer do
  subject(:analyzer) { described_class.new }

  it "определяет негативную тональность" do
    result = analyzer.analyze(name: "Боб", comment: "Всё ужасно, я очень недоволен и разочарован")
    expect(result[:sentiment]).to eq("negative")
    expect(result[:sentiment_score]).to be < 0
    expect(result[:source]).to eq("heuristic")
  end

  it "определяет позитивную тональность" do
    result = analyzer.analyze(name: "Аня", comment: "Спасибо большое, всё отлично и супер!")
    expect(result[:sentiment]).to eq("positive")
    expect(result[:sentiment_score]).to be > 0
  end

  it "классифицирует предложение о работе" do
    result = analyzer.analyze(name: "HR", comment: "У нас открыта вакансия Ruby-разработчика")
    expect(result[:category]).to eq("job_offer")
    expect(result[:priority]).to eq("high")
  end

  it "классифицирует сотрудничество" do
    result = analyzer.analyze(name: "CEO", comment: "Предлагаем сотрудничество, есть заказ на проект")
    expect(result[:category]).to eq("collaboration")
  end

  it "распознаёт вопрос по знаку вопроса" do
    result = analyzer.analyze(name: "Гость", comment: "Сколько стоит разработка сайта?")
    expect(result[:category]).to eq("question")
  end

  it "всегда генерирует черновик ответа с обращением по имени" do
    result = analyzer.analyze(name: "Мария", comment: "Здравствуйте")
    expect(result[:suggested_reply]).to include("Мария")
  end
end
