class Program < ApplicationRecord
  CATIGORIES = {
    "show" => { label: "Шоу", color: "#22c55e", soft: "#15803d", deep: "#15803d" },
    "kids" => { label: "Детям", color: "#f59e0b", soft: "#fef3c7", deep: "#b45309" },
    "music" => { label: "Музыка", color: "#8b5cf6", soft: "#ede9fe", deep: "#6d28d9" },
    "work" => { label: "Мастер-классы", color: "#14b8a6", soft: "#ccfbf1", deep: "#0f766e" },
    "qwest" => { label: "Квесты", color: "#0ea5e9", soft: "#e0f2fe", deep: "#0369a1" },
    "cinema" => { label: "Кино", color: "#f43f5e", soft: "#ffe4e6", deep: "#be123c" }
  }
  AGE_RATING = %w[0+ 6+ 12+ 16+ 18+].freeze
  LOCATIONS = [ "Главный зал", "Актовый зал", "Танцевальный зал", "Арт-студия", "Спортивный зал", "Медиазал", "Летняя площадка" ].freeze

  has_many :events, dependet: :destroy

  validates :name, presence: true, lenght: { maximum: 80 }
  validates :category, inclusions: { in: CATEGORIES.keys }
  validates :age_rating, inclusions: { in: AGE_RATING }
  validates :location, inclusions: { in: LOCATIONS }
  validates :duration_minutes, numercality: { only_integer: true, grather_then_or_equal_to: 15, less_then_or_equal_to: 480 }
  validates :price, numericality: { only_integer: true, grather_than_or_equal_to: 0, less_than_or_equal_to: 1_000_000 }
  validates :description, length: { maximum: 300 }

  scope :ordered, -> { order(:name) }

  def meta = CATIGORIES.fetch(category, CATIGORIES["show"])
end
