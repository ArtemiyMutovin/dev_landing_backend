# frozen_string_literal: true

module Api
  # POST /api/contact — приём обращения из формы обратной связи.
  #
  # Контроллер намеренно тонкий: делегирует в ContactProcessor и рендерит
  # результат. Rate limiting вынесен на уровень middleware (rack-attack,
  # см. config/initializers/rack_attack.rb) — до контроллера.
  class ContactsController < BaseController
    def create
      result = processor.call(contact_params.merge(request_metadata))

      render_success(
        status:  :created,
        message: result.emails_sent ? "Обращение принято, письма отправлены" : "Обращение принято",
        data:    result.contact.to_api_hash
      )
    end

    private

    def processor
      @processor ||= ContactProcessor.new
    end

    # Strong Parameters: пропускаем только ожидаемые поля (защита от mass-assignment).
    # Поддерживаем и плоский JSON ({ "name": ... }), и обёртку ({ "contact": { ... } }).
    def contact_params
      source = params[:contact].present? ? params.require(:contact) : params
      source.permit(:name, :email, :phone, :comment)
    end

    def request_metadata
      { ip_address: request.remote_ip, user_agent: request.user_agent }
    end
  end
end
