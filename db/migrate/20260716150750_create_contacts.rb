class CreateContacts < ActiveRecord::Migration[7.2]
  def change
    create_table :contacts do |t|
      # Данные формы
      t.string :name,    null: false
      t.string :email,   null: false
      t.string :phone,   null: false
      t.text   :comment, null: false

      # Результаты AI-анализа обращения
      t.string :sentiment                        # positive | neutral | negative
      t.float  :sentiment_score                  # -1.0 .. 1.0
      t.string :category                         # job_offer | collaboration | question | feedback | spam | other
      t.string :priority                         # low | medium | high
      t.text   :suggested_reply                  # черновик ответа
      t.string :ai_source, default: "pending"    # anthropic | heuristic

      # Метаданные
      t.string :status, default: "received", null: false # received | processed | failed
      t.string :ip_address
      t.string :user_agent

      t.timestamps
    end

    add_index :contacts, :created_at
    add_index :contacts, :category
  end
end
