class Program < ApplicationRecord
  CATEGORIES = {
    "show"   => { label: "Шоу",           color: "#22c55e", soft: "#dcfce9", deep: "#15803d" },
    "kids"   => { label: "Детям",         color: "#f59e0b", soft: "#fef3c7", deep: "#b45309" },
    "music"  => { label: "Музыка",        color: "#8b5cf6", soft: "#ede9fe", deep: "#6d28d9" },
    "work"   => { label: "Мастер-классы", color: "#14b8a6", soft: "#ccfbf1", deep: "#0f766e" },
    "quest"  => { label: "Квесты",        color: "#0ea5e9", soft: "#e0f2fe", deep: "#0369a1" },
    "cinema" => { label: "Кино",          color: "#f43f5e", soft: "#ffe4e6", deep: "#be123c" }
  }.freeze
  AGE_RATINGS = %w[0+ 6+ 12+ 16+ 18+].freeze
  LOCATIONS = [ "Главный зал", "Актовый зал", "Танцевальный зал", "Арт-студия",
               "Спортивный зал", "Медиазал", "Летняя площадка" ].freeze

  has_many :events, dependent: :destroy

  validates :name, presence: true, length: { maximum: 80 }
  validates :category, inclusion: { in: CATEGORIES.keys }
  validates :age_rating, inclusion: { in: AGE_RATINGS }
  validates :location, inclusion: { in: LOCATIONS }
  validates :duration_minutes, numericality: { only_integer: true, greater_than_or_equal_to: 15, less_than_or_equal_to: 480 }
  validates :price, numericality: { only_integer: true, greater_than_or_equal_to: 0, less_than_or_equal_to: 1_000_000 }
  validates :description, length: { maximum: 300 }

  scope :ordered, -> { order(:name) }

  def meta = CATEGORIES.fetch(category, CATEGORIES["show"])
end
