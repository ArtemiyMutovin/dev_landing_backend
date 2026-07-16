# frozen_string_literal: true

module Api
  # GET /api/metrics — статистика обращений (хранится в файле storage/metrics.json).
  class MetricsController < BaseController
    def show
      render_success(data: MetricsRepository.new.snapshot)
    end
  end
end
