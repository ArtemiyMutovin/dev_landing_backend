Rails.application.routes.draw do
  namespace :api do
    # Форма обратной связи
    post "contact", to: "contacts#create"

    # Сервисные эндпоинты
    get "health",  to: "health#show"
    get "metrics", to: "metrics#show"
  end

  # Технический health-check Rails (для load balancer)
  get "up" => "rails/health#show", as: :rails_health_check

  # Лендинг отдаётся статикой из public/index.html
end
