class CreateEvents < ActiveRecord::Migration[8.0]
  def change
    create_table :events do |t|
      t.references :program,          null: false, foreign_key: true
      t.date       :date,             null: false
      t.time       :start_time,       null: false
      t.integer    :duration_minutes, null: false, default: 60
      t.string     :location,         null: false
      t.integer    :price,            null: false, default: 0
      t.boolean    :cancelled,        null: false, default: false
      t.timestamps
    end
    add_index :events, [ :date, :location ]
  end
end
