source "https://rubygems.org"

gem "rails", "~> 7.2.3", ">= 7.2.3.1"

# Database — SQLite для простоты локального запуска (см. README про переезд на PostgreSQL)
gem "sqlite3", ">= 1.4"

# Web server
gem "puma", ">= 5.0"

# CORS для доступа фронтенда к API
gem "rack-cors"

# Загрузка переменных окружения из .env
gem "dotenv-rails"

# Официальный SDK Anthropic для AI-анализа обращений
gem "anthropic", "~> 1.55"

# Rate limiting (защита от спама) — идиоматичное решение вместо самописного
gem "rack-attack"

# Структурированное логирование запросов в одну строку
gem "lograge"

# Русские переводы и правила плюрализации для сообщений валидации
gem "rails-i18n"

# Windows does not include zoneinfo files, so bundle the tzinfo-data gem
gem "tzinfo-data", platforms: %i[ windows jruby ]

# Reduces boot times through caching; required in config/boot.rb
gem "bootsnap", require: false

group :development, :test do
  gem "debug", platforms: %i[ mri windows ], require: "debug/prelude"
  gem "brakeman", require: false

  # Тестирование
  gem "rspec-rails", "~> 7.0"
  gem "factory_bot_rails"
  gem "webmock" # мокаем внешние HTTP-запросы к AI в тестах
end
