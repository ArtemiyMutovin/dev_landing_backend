require_relative "boot"

require "rails"
# Pick the frameworks you want:
require "active_model/railtie"
require "active_job/railtie"
require "active_record/railtie"
require "active_storage/engine"
require "action_controller/railtie"
require "action_mailer/railtie"
require "action_mailbox/engine"
require "action_text/engine"
require "action_view/railtie"
require "action_cable/engine"
# require "rails/test_unit/railtie"

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

module DevLandingBackend
  class Application < Rails::Application
    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 7.2

    # file_delivery_method требуется вручную (в инициализаторе почты),
    # поэтому исключаем его из Zeitwerk.
    config.autoload_lib(ignore: %w[assets tasks file_delivery_method.rb])

    # ── Наши настройки приложения ─────────────────────────────
    # Rate limiting (rack-attack). Настройка — в config/initializers/rack_attack.rb.
    config.middleware.use Rack::Attack

    # Логирование запросов в файл делает lograge (config/initializers/lograge.rb).

    # Отдаём статический лендинг (public/index.html) даже в API-режиме
    config.public_file_server.enabled = true

    # Единообразный формат времени в JSON-ответах (ISO 8601)
    config.active_support.use_standard_json_time_format = true

    # Локаль по умолчанию — русский (сообщения валидации на русском)
    config.i18n.default_locale = :ru
    config.i18n.available_locales = %i[ru en]

    # Configuration for the application, engines, and railties goes here.
    #
    # These settings can be overridden in specific environments using the files
    # in config/environments, which are processed later.
    #
    # config.time_zone = "Central Time (US & Canada)"
    # config.eager_load_paths << Rails.root.join("extras")

    # Only loads a smaller set of middleware suitable for API only apps.
    # Middleware like session, flash, cookies can be added back manually.
    # Skip views, helpers and assets when generating a new resource.
    config.api_only = true
  end
end
