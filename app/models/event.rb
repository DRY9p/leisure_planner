class Event < ApplicationRecord
  belongs_to :program

  validates :date, :start_time, presence: true
  validates :location, inclusion: { in: Program::LOCATIONS }
  validates :duration_minutes, numericality: { only_integer: true, greater_than_or_equal_to: 15, less_than_or_equal_to: 480 }
  validates :price, numericality: { only_integer: true, greater_than_or_equal_to: 0, less_than_or_equal_to: 1_000_000 }

  scope :on,      ->(date)  { where(date: date) }
  scope :between, ->(range) { where(date: range) }

  # Фильтры: категория — по белому списку, поиск — только через bind-параметры.
  scope :matching, ->(category: nil, q: nil) {
    scope = joins(:program).includes(:program)
    scope = scope.where(programs: { category: category }) if Program::CATEGORIES.key?(category)
    if q.present?
      pattern = "%#{sanitize_sql_like(q.downcase.tr('ё', 'е'))}%"
      scope.where("translate(lower(programs.name || ' ' || coalesce(programs.description, '') || ' ' || events.location), 'ё', 'е') LIKE :pattern", pattern: pattern)
    else
      scope
    end
  }

  def self.overlapping(event)
    return none if event.cancelled? || event.date.blank? || event.start_time.blank?
    s = event.start_minutes
    e = s + event.duration_minutes.to_i
    where(date: event.date, location: event.location, cancelled: false)
      .where.not(id: event.id)
      .where("extract(hour from start_time) * 60 + extract(minute from start_time) < :e
              AND :s < extract(hour from start_time) * 60 + extract(minute from start_time) + duration_minutes", s: s, e: e)
  end

  def start_minutes = start_time.hour * 60 + start_time.min
  def starts_hm     = start_time.strftime("%H:%M")
  def ends_hm
    m = start_minutes + duration_minutes
    format("%02d:%02d", (m / 60) % 24, m % 60)
  end
end
