# Dev Landing Backend

Бэкенд-сервис для лендинг-презентации разработчика: REST API формы обратной связи
с валидацией, отправкой email-уведомлений, rate limiting, логированием и
**AI-анализом обращений** (тональность, классификация, авто-черновик ответа).

Реализует полный цикл из задания:
**запрос → валидация → бизнес-логика → AI → отправка писем → ответ.**

---

## Содержание

1. [Как запустить проект](#1-как-запустить-проект)
2. [Стек технологий](#2-стек-технологий)
3. [Архитектура](#3-архитектура)
4. [Реализация API](#4-реализация-api)
5. [AI-интеграция](#5-ai-интеграция)
6. [Что сделано с помощью AI](#6-что-сделано-с-помощью-ai)
7. [Хранение данных](#7-хранение-данных)

---

## 1. Как запустить проект

### Требования

- Ruby 3.4 (проект разрабатывался на 3.4.1)
- Bundler 2.x
- SQLite 3

### Установка и запуск (4 шага)

```bash
# 1. Установить зависимости
bundle install

# 2. Создать файл переменных окружения из примера
cp .env.example .env
#    Работает и без правок. При желании задайте ANTHROPIC_API_KEY и др. (таблица ниже).

# 3. Создать БД и применить миграции
bin/rails db:prepare

# 4. Запустить сервер
bin/rails server            # http://localhost:3000
```

Готово. Откройте в браузере:

- **http://localhost:3000** — лендинг с рабочей формой обратной связи;
- **http://localhost:3000/docs.html** — интерактивная документация API (Swagger).

**Быстрая проверка из терминала:**

```bash
# статус сервиса
curl http://localhost:3000/api/health

# отправка обращения
curl -X POST http://localhost:3000/api/contact \
  -H "Content-Type: application/json" \
  -d '{"name":"Иван","email":"ivan@example.com","phone":"+79991234567","comment":"Хочу обсудить проект"}'
```

> **Примечание.** Приложению нужен Ruby 3.4 (см. `.ruby-version`). Если используете
> rbenv/rvm/asdf — переключитесь на 3.4.1 перед `bundle install`. Порт по умолчанию
> 3000; занят — запустите `bin/rails server -p 3001`.

### Переменные окружения (`.env`)

| Переменная            | Назначение                                             | По умолчанию        |
|-----------------------|--------------------------------------------------------|---------------------|
| `OWNER_EMAIL`         | Email владельца — получатель писем                     | `owner@example.com` |
| `OWNER_NAME`          | Имя владельца (подпись в письмах)                      | `Site Owner`        |
| `MAIL_FROM`           | Адрес отправителя                                      | `no-reply@example.com` |
| `ANTHROPIC_API_KEY`   | Ключ Anthropic. **Пусто → AI работает в fallback**     | *(пусто)*           |
| `AI_MODEL`            | Модель Claude                                          | `claude-haiku-4-5`  |
| `AI_ENABLED`          | Включить AI                                            | `true`              |
| `AI_TIMEOUT`          | Таймаут запроса к AI (сек), потом fallback             | `15`                |
| `RATE_LIMIT_MAX`      | Макс. запросов с одного IP за окно                     | `5`                 |
| `RATE_LIMIT_WINDOW`   | Длительность окна (сек)                                | `60`                |
| `MAIL_DELIVERY`       | `file` (демо, .eml в файлы) или `smtp` (реальная почта)| `file`              |
| `SMTP_*`              | Настройки SMTP (при `MAIL_DELIVERY=smtp`)              | —                   |
| `CORS_ORIGINS`        | Разрешённые источники CORS через запятую               | `*`                 |

> **AI-ключ.** Без `ANTHROPIC_API_KEY` сервис полностью рабочий — AI-анализ
> выполняет локальный эвристический fallback. Задайте ключ в `.env`, чтобы
> включить реальный анализ через Claude.

### Тесты

```bash
bundle exec rspec           # 36 примеров: модель, сервисы, AI, request-спеки, mailer
```

### Внешний доступ (по желанию)

Отдельный хостинг не требуется, проект запускается локально по инструкции выше.
Если нужна **публичная ссылка** на API (например, для проверки с другого
устройства), проще всего через ngrok:

```bash
bin/rails server            # терминал 1
ngrok http 3000             # терминал 2 → публичный https-URL
```

Проект также контейнеризирован (production-ready `Dockerfile`) и содержит
`render.yaml` — при желании разворачивается на любом Docker-хостинге (Render,
Railway, Fly.io) одной сборкой. Подробности — в комментариях `render.yaml`.

---

## 2. Стек технологий

**Backend**
- **Ruby 3.4 + Ruby on Rails 7.2 (API-only)** — зрелый фреймворк с сильными
  соглашениями, ActiveRecord, ActionMailer, встроенной обработкой параметров и
  middleware-стеком «из коробки».
- **SQLite 3** — БД для хранения обращений. Выбор осознанный: задание не требует
  БД и делает акцент на файловом хранилище, а SQLite даёт запуск одной командой
  без поднятия сервера. Благодаря ActiveRecord переезд на PostgreSQL — это смена
  адаптера в `config/database.yml`, а не переписывание кода (см. раздел
  «Хранение данных»).
- **Puma** — веб-сервер.

**AI**
- **Anthropic Claude** (модель `claude-haiku-4-5` — быстрая и дешёвая, чего
  достаточно для классификации). Используется **официальный SDK** (гем
  `anthropic`) и **structured outputs** (`output_config.format`): формат ответа
  гарантируется JSON-схемой, а не инструкцией в промпте.

**Инфраструктура**
- `dotenv-rails` — переменные окружения из `.env`.
- `rack-cors` — CORS.
- **`rack-attack`** — rate limiting (на файловом кеше).
- **`lograge`** — структурированное логирование запросов в файл (JSON).
- **`rails-i18n`** — русская локализация сообщений валидации (с корректной
  плюрализацией).
- Кастомный delivery method для ActionMailer, доставка писем в `.eml`-файлы
  для демонстрации без реального SMTP.

**Фронтенд**
- Одностраничный лендинг (`public/index.html`) без сборки: презентация
  разработчика + форма обратной связи, которая ходит в API через `fetch`.
  Показывает результат AI-анализа (тональность, тип, приоритет, черновик ответа),
  обрабатывает ошибки валидации и rate limit. Машинные enum-коды API
  (`neutral`, `collaboration`…) переводятся в русские подписи на стороне клиента,
  API остаётся машиночитаемым, локализация на слое отображения.

**Тесты**
- `rspec-rails`, `factory_bot_rails`, `webmock` (мокаем внешние вызовы AI).

**Почему Ruby, а не PHP/Python (из списка задания).** Ruby on Rails — мой
основной рабочий стек, и именно на нём я пишу код.
Писать тестовое на незнакомом языке (PHP/Python) значило бы показать код заметно
хуже своего реального уровня с чужими для меня антипаттернами вместо best
practices. Поэтому я сознательно выбрал Ruby: так видно мой настоящий уровень
владения архитектурой и инструментами. Все требования задания (валидация,
обработка ошибок, rate limiting, логирование, файловое хранилище, AI + fallback,
Swagger, CORS) реализованы полностью и на идиоматичных для экосистемы решениях
(rack-attack, lograge, официальный SDK Anthropic, structured outputs).

---

## 3. Архитектура

Слоистая структура **Controllers → Services → Repositories**. Контроллеры
тонкие, вся бизнес-логика в сервисах, доступ к данным в репозиториях.

```
app/
├── controllers/api/
│   ├── base_controller.rb      # глобальный обработчик ошибок (rescue_from)
│   ├── contacts_controller.rb  # POST /api/contact (rate limit + делегирование)
│   ├── health_controller.rb    # GET  /api/health
│   └── metrics_controller.rb   # GET  /api/metrics
├── services/
│   ├── contact_processor.rb    # ОРКЕСТРАТОР полного цикла
│   └── ai/
│       ├── comment_analyzer.rb   # AI-анализ (Anthropic) + выбор fallback
│       ├── anthropic_client.rb   # обёртка над официальным SDK (structured outputs)
│       └── heuristic_analyzer.rb # локальный fallback без внешних сервисов
├── repositories/
│   ├── contact_repository.rb   # работа с обращениями (ActiveRecord)
│   └── metrics_repository.rb   # файловая статистика (storage/metrics.json)
├── mailers/
│   └── contact_mailer.rb       # письмо владельцу + копия пользователю
└── models/
    └── contact.rb              # валидация + санитизация ввода

config/initializers/
├── rack_attack.rb              # rate limiting (rack-attack на файловом кеше)
├── lograge.rb                  # логирование запросов в log/requests.log (JSON)
└── mail.rb                     # выбор способа доставки писем

lib/
├── file_delivery_method.rb      # доставка писем в .eml (демо-режим)
└── errors.rb                    # доменные ошибки (знают свой HTTP-статус)
```

### Паттерны проектирования

- **Layered architecture** — чёткое разделение ответственности по слоям.
- **Service Object** (`ContactProcessor`) — инкапсулирует сценарий обработки
  обращения; все зависимости внедряются через конструктор → легко тестировать.
- **Repository** — абстракция хранилища: сервисы не знают, ActiveRecord это,
  файл или что-то ещё.
- **Strategy / Graceful Degradation** — `CommentAnalyzer` выбирает между реальным
  AI и эвристикой; интерфейс результата одинаковый.
- **Dependency Injection** — сервисы принимают зависимости в конструкторе
  (анализатор, репозиторий, mailer), что делает их тестируемыми без моков сети.

### Поток обработки `POST /api/contact`

```
Request
  → Rack::Attack (rate limit)              # 429, если превышен лимит по IP
  → CORS
  → lograge (лог запроса в файл)
  → ContactsController#create
      → ContactProcessor#call
          → валидация (Contact#valid?)     # 422, если данные некорректны
          → Ai::CommentAnalyzer#analyze    # AI (structured outputs) или fallback
          → ContactRepository#save!        # запись в БД
          → ContactMailer (owner + user)   # письма
          → MetricsRepository#record       # файловая статистика
  → JSON-ответ (201)
```

---

## 4. Реализация API

Базовый URL: `http://localhost:3000`

### `POST /api/contact` — приём обращения

Принимает плоский JSON или обёртку `{ "contact": { ... } }`.

**Тело запроса:**

| Поле      | Тип    | Правила                       |
|-----------|--------|-------------------------------|
| `name`    | string | 2–100 символов                |
| `email`   | string | валидный email                |
| `phone`   | string | `+`, цифры, пробелы, `()-`, 7–20 символов |
| `comment` | string | 5–2000 символов               |

**Пример запроса:**

```bash
curl -X POST http://localhost:3000/api/contact \
  -H "Content-Type: application/json" \
  -d '{
    "name": "Иван Петров",
    "email": "ivan@example.com",
    "phone": "+7 999 123-45-67",
    "comment": "Здравствуйте! Хочу обсудить сотрудничество по проекту на Rails."
  }'
```

**Ответ `201 Created`:**

```json
{
  "status": "ok",
  "message": "Обращение принято, письма отправлены",
  "data": {
    "id": 1,
    "name": "Иван Петров",
    "email": "ivan@example.com",
    "phone": "+7 999 123-45-67",
    "comment": "Здравствуйте! Хочу обсудить сотрудничество по проекту на Rails.",
    "status": "processed",
    "created_at": "2026-07-16T15:27:37Z",
    "ai_analysis": {
      "sentiment": "positive",
      "sentiment_score": 0.45,
      "category": "collaboration",
      "priority": "high",
      "suggested_reply": "Здравствуйте, Иван Петров! Благодарю за предложение...",
      "source": "heuristic"
    }
  }
}
```

**Ошибка валидации `422 Unprocessable Content`:**

```json
{
  "error": {
    "code": "validation_error",
    "message": "Проверьте правильность заполнения полей",
    "details": {
      "email": ["имеет неверное значение"],
      "comment": ["недостаточной длины (не может быть меньше 5 символов)"]
    }
  }
}
```

**Превышение лимита `429 Too Many Requests`** (заголовки `Retry-After`,
`X-RateLimit-Limit`, `X-RateLimit-Remaining`):

```json
{ "error": { "code": "rate_limit_exceeded", "message": "Слишком много запросов. Попробуйте позже." } }
```

### `GET /api/health` — статус сервиса

```bash
curl http://localhost:3000/api/health
```

```json
{
  "status": "ok",
  "data": {
    "service": "dev-landing-backend",
    "status": "ok",
    "time": "2026-07-16T15:27:37Z",
    "checks": { "database": "ok", "ai": "fallback", "mail_mode": "file" }
  }
}
```

### `GET /api/metrics` — статистика обращений

```bash
curl http://localhost:3000/api/metrics
```

```json
{
  "status": "ok",
  "data": {
    "total": 4, "processed": 4, "failed": 1, "rate_limited": 5,
    "by_sentiment": { "positive": 1, "neutral": 3 },
    "by_category":  { "collaboration": 1, "other": 3 },
    "by_priority":  { "high": 1, "medium": 3 },
    "by_ai_source": { "heuristic": 4 },
    "last_contact_at": "2026-07-16T15:27:52Z",
    "started_at": "2026-07-16T15:27:37Z"
  }
}
```

### HTTP-статусы

| Код | Когда                                    |
|-----|------------------------------------------|
| 201 | Обращение принято и обработано           |
| 200 | health / metrics                         |
| 400 | Отсутствует обязательный параметр        |
| 422 | Данные не прошли валидацию               |
| 429 | Превышен rate limit                      |
| 500 | Непредвиденная ошибка (детали — в логах) |

Единый обработчик ошибок — `Api::BaseController` (`rescue_from`): любое
исключение превращается в аккуратный JSON `{ "error": { code, message, details } }`
с корректным статусом. Стек-трейсы наружу не отдаются, но пишутся в лог.

**Валидация и безопасность:**
- Strong Parameters — принимаются только ожидаемые поля (защита от mass-assignment).
- Санитизация ввода в модели — обрезка пробелов, нижний регистр email, удаление
  управляющих символов (защита от инъекций в письма/логи).
- Валидации на уровне модели (presence, format, length).

---

## 5. AI-интеграция

### Что делает AI

Один запрос к Claude выполняет сразу **три** функции из списка задания —
это экономит токены и время:

1. **Анализ тональности** (`sentiment` + числовой `sentiment_score`).
2. **Классификация типа обращения** (`category`: предложение работы,
   сотрудничество, вопрос, отзыв, спам, прочее).
3. **Генерация черновика ответа** (`suggested_reply`) — готовый вежливый текст,
   который владелец может отправить.

Плюс оценка приоритета (`priority`). Результат сохраняется в БД, попадает в письмо
владельцу (с готовым черновиком) и в ответ API.

### Провайдер и клиент

- **Anthropic Claude**, модель `claude-haiku-4-5`.
- **Официальный SDK** (гем `anthropic`), обёрнут в
  `app/services/ai/anthropic_client.rb` (только транспорт; бизнес-логика — в
  `CommentAnalyzer`).
- **Structured outputs** (`output_config.format` + JSON-схема
  `CommentAnalyzer::RESPONSE_SCHEMA`): модель физически не может вернуть JSON
  «не той» формы, а enum-поля исключают недопустимые значения sentiment /
  category / priority. Это надёжнее, чем парсить JSON из свободного текста.

### Graceful fallback

Ключевое требование задания — **сервис продолжает работать, если AI недоступен.**
Реализовано на двух уровнях:

1. `CommentAnalyzer` оборачивает вызов AI в `rescue`. Любая проблема (нет ключа,
   таймаут, ошибка сети/квоты, некорректный JSON) → лог + переход на
   `HeuristicAnalyzer`.
2. `HeuristicAnalyzer` — локальный анализатор на правилах (словари тональности,
   ключевые слова категорий, эвристика приоритета). Не ходит в сеть, всегда
   возвращает результат в том же формате.

Поле `ai_analysis.source` в ответе показывает, что сработало: `anthropic` или
`heuristic`. Так «полный цикл» запроса завершается всегда.

### Использованный промпт и схема

Системный промпт (`Ai::CommentAnalyzer::SYSTEM_PROMPT`) описывает роль и правила
классификации; сам **формат** задаётся не промптом, а JSON-схемой structured
outputs (`RESPONSE_SCHEMA`):

```
Ты — ассистент разработчика, который разбирает обращения из формы обратной связи.
Проанализируй обращение и заполни поля результата.

Категории:
- job_offer: предложение работы/вакансия
- collaboration: предложение о сотрудничестве/проекте/заказе
- question: вопрос по услугам, стеку, условиям
- feedback: отзыв, благодарность, замечание
- spam: реклама, нерелевантные рассылки
- other: всё остальное

sentiment_score — число от -1.0 до 1.0.
suggested_reply — вежливый черновик ответа на русском, 1–3 предложения, по имени.
```

Схема (enum-поля гарантируют допустимые значения):

```json
{
  "type": "object",
  "required": ["sentiment", "sentiment_score", "category", "priority", "suggested_reply"],
  "properties": {
    "sentiment": { "enum": ["positive", "neutral", "negative"] },
    "sentiment_score": { "type": "number" },
    "category": { "enum": ["job_offer", "collaboration", "question", "feedback", "spam", "other"] },
    "priority": { "enum": ["low", "medium", "high"] },
    "suggested_reply": { "type": "string" }
  }
}
```

Пользовательское сообщение содержит имя, email и комментарий. Дополнительно
результат нормализуется в коде (defense in depth).

---

## 6. Что сделано с помощью AI

Проект написан с использованием AI-ассистента (Claude Code) как парного
инструмента. Ниже — честно о том, что и как.

**Что генерировалось с помощью AI:**
- Скелет слоёв (контроллеры, сервисы, репозитории) по описанной архитектуре.
- Boilerplate: миграция, фабрики, структура RSpec-спеков.
- Первый черновик лендинга (`public/index.html`) и OpenAPI-спецификации.
- Тексты писем и README.

**Примеры промптов:**
- «Сгенерируй слоистую структуру Rails API-only: контроллеры → сервисы →
  репозитории для формы обратной связи».
- «Напиши тонкий клиент к Anthropic Messages API на net/http с таймаутом и
  обработкой ошибок».
- «Составь RSpec request-спеки на сценарии 201 / 422 / 429».

**Рефакторинг под best practices (важно).** Первая версия содержала самописные
решения: rate limiter на `FileStore`, Rack-middleware для логирования и AI-клиент
на «голом» `net/http` с парсингом JSON регуляркой. По принципу «не изобретать
велосипед» они заменены на идиоматичные библиотеки:
- rate limiting → **rack-attack** (заодно устранён баг конкурентности: у
  самописного read-modify-write на `FileStore` не было атомарного инкремента);
- логирование → **lograge**;
- AI → **официальный SDK `anthropic` + structured outputs** вместо ручного HTTP и
  regex-парсинга.

**Что ещё пришлось править вручную / что потребовало внимания:**
- **Конфигурация ActionMailer** — настройка `delivery_method` в инициализаторе
  применялась слишком поздно (после railtie ActionMailer); исправлено через
  `ActiveSupport.on_load(:action_mailer)`.
- **Zeitwerk vs ручной require** — custom delivery method требует ручного
  `require` и исключения из автозагрузки, чтобы не конфликтовать с Zeitwerk.
- **Эвристический анализатор** — `%w[]` разбивает фразы по пробелам, из-за чего
  короткие токены (предлог «в») ложно матчили любой текст; словари переписаны на
  одиночные токены и стемы (`ваканси` вместо `вакансия`).
- **Тесты SDK** — WebMock без заголовка `Content-Type: application/json` заставлял
  SDK не парсить тело ответа; в стабах явно выставлен заголовок.

Каждый слой проверялся вручную запуском (curl, `rails runner`, rspec): все
эндпоинты и fallback протестированы на реальных запросах.

---

## 7. Хранение данных

Гибрид: реляционная БД для сущностей + файлы для служебных данных (как в задании).

### Обращения — SQLite (ActiveRecord)

Таблица `contacts` хранит данные формы и результат AI-анализа. Модель `Contact`
отвечает за валидацию и санитизацию. Выбор SQLite объяснён в разделе «Стек».
Переезд на PostgreSQL — правка `config/database.yml` + gem `pg`, код не меняется.

### Логи запросов — файл `log/requests.log`

**lograge** пишет каждый запрос одной строкой JSON в отдельный файл (не смешивая
с общим логом Rails): метод, путь, статус, длительность, а также добавленные нами
время, IP, request_id, user-agent, params. Формат удобно грепать и парсить (`jq`).

```json
{"method":"POST","path":"/api/contact","status":201,"duration":42.1,"time":"2026-07-16T16:11:13.210Z","ip":"127.0.0.1","request_id":"...","user_agent":"curl/7.81.0","params":{}}
```

### Rate limiting — файловый кеш `storage/rate_limit/`

**rack-attack** с хранилищем `ActiveSupport::Cache::FileStore` (файловое
кеширование, как предложено в задании). Троттлинг: N запросов с одного IP за окно
на `POST /api/contact`; лимит и окно — через `.env`. rack-attack обеспечивает
атомарный инкремент счётчика (безопасно при конкурентных запросах). При
превышении возвращается 429 в едином формате API с заголовками `Retry-After`,
`X-RateLimit-Limit`, `X-RateLimit-Remaining`.

### Статистика — файл `storage/metrics.json`

`MetricsRepository` ведёт агрегированную статистику в JSON: счётчики по
тональности, категориям, приоритетам, источнику анализа, а также число неудач и
срабатываний rate limit. Запись атомарна (read-modify-write под блокировкой файла
`flock` + внутрипроцессный `Mutex`), чтобы конкурентные запросы не затирали
счётчики.

### Письма — `.eml`-файлы `storage/mails/` (демо-режим)

Без реального SMTP письма сохраняются как `.eml` через кастомный delivery method
(`lib/file_delivery_method.rb`) — их можно открыть и прочитать. Для реальной
отправки: `MAIL_DELIVERY=smtp` + настройки `SMTP_*` в `.env`.

---

## Структура ответов API — кратко

| Успех | Ошибка |
|-------|--------|
| `{ "status": "ok", "message": "...", "data": {...} }` | `{ "error": { "code": "...", "message": "...", "details": {...} } }` |

## Примеры запросов

- **Postman:** импортируйте `postman_collection.json` из корня репозитория.
- **curl:** примеры — в разделе [4. Реализация API](#4-реализация-api).
