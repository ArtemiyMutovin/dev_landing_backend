# frozen_string_literal: true

require "json"

# Файловое хранилище статистики обращений (storage/metrics.json).
#
# По ТЗ статистику можно хранить в файле. Используем JSON + блокировку файла
# (flock) и внутрипроцессный Mutex, чтобы конкурентные запросы не затирали
# счётчики. Каждая запись выполняется атомарно по схеме read-modify-write.
class MetricsRepository
  DEFAULT = {
    "total"        => 0,
    "processed"    => 0,
    "failed"       => 0,
    "rate_limited" => 0,
    "by_sentiment" => {},
    "by_category"  => {},
    "by_priority"  => {},
    "by_ai_source" => {},
    "last_contact_at" => nil,
    "started_at"      => nil
  }.freeze

  def initialize(path = Rails.root.join("storage", "metrics.json"))
    @path = path
    @mutex = Mutex.new
  end

  # Учесть успешно обработанное обращение вместе с результатами AI-анализа.
  def record_contact(contact)
    update do |data|
      data["total"]     += 1
      data["processed"] += 1
      bump(data["by_sentiment"], contact.sentiment)
      bump(data["by_category"],  contact.category)
      bump(data["by_priority"],  contact.priority)
      bump(data["by_ai_source"], contact.ai_source)
      data["last_contact_at"] = Time.now.utc.iso8601
    end
  end

  def record_failure
    update { |data| data["failed"] += 1 }
  end

  def record_rate_limited
    update { |data| data["rate_limited"] += 1 }
  end

  # Прочитать снимок статистики (для GET /api/metrics)
  def snapshot
    @mutex.synchronize { read_unsafe }
  end

  private

  def bump(hash, key)
    return if key.nil?

    hash[key] = (hash[key] || 0) + 1
  end

  # Атомарное read-modify-write под межпроцессной и внутрипроцессной блокировкой.
  def update
    @mutex.synchronize do
      FileUtils.mkdir_p(File.dirname(@path))
      File.open(@path, File::RDWR | File::CREAT, 0o644) do |f|
        f.flock(File::LOCK_EX)
        data = parse(f.read)
        data["started_at"] ||= Time.now.utc.iso8601
        yield data
        f.rewind
        f.truncate(0)
        f.write(JSON.pretty_generate(data))
      end
    end
  end

  def read_unsafe
    return DEFAULT.dup unless File.exist?(@path)

    parse(File.read(@path))
  end

  def parse(raw)
    raw = raw.to_s.strip
    return DEFAULT.dup if raw.empty?

    DEFAULT.merge(JSON.parse(raw))
  rescue JSON::ParserError
    DEFAULT.dup
  end
end
