class CreatePrograms < ActiveRecord::Migration[8.0]
  def change
    create_table :programs do |t|
      t.string  :name,             null: false, limit: 80
      t.string  :category,         null: false, default: "show"
      t.string  :age_rating,       null: false, default: "6+"
      t.integer :duration_minutes, null: false, default: 60
      t.integer :price,            null: false, default: 0
      t.string  :location,         null: false
      t.text    :description
      t.timestamps
    end
    add_index :programs, :category
  end
end
