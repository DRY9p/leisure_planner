class CalendarController < ApplicationController
  allow_unauthenticated_access

  def show
    @today = Date.current
    @selected = params[:date] == "none" ? nil : (parse_date(params[:date]) || @today)
    @month = parse_month(params[:month]) || (@selected || @today).beginning_of_month
    @category = Program::CATEGORIES.key?(params[:cat]) ? params[:cat] : "all"
    @q = params[:q].to_s.strip.presence

    @grid_start = @month.beginning_of_week(:monday)
    month_events = Event.between(@month.all_month)
    @month_total = month_events.count
    filtered = Event.between(@grid_start..(@grid_start + 41.days)).matching(category: @category, q: @q)
    @month_shown = filtered.where(date: @month.all_month).count
    @by_date = filtered.order(:start_time).group_by(&:date)

    if @selected
      @day_events = Event.on(@selected).matching(category: @category, q: @q).order(:start_time).to_a
      @day_hidden = Event.on(@selected).count - @day_events.size
      @nearest = nearest_date
    end
  end

  private
    def parse_date(value)
      Date.strptime(value.to_s, "%Y-%m-%d")
    rescue ArgumentError, Date::Error
      nil
    end

    def parse_month(value) = Date.strptime("#{value}-01", "%Y-%m-%d") rescue nil

    def nearest_date
      scope = Event.matching(category: @category, q: @q).where(cancelled: false).where.not(date: @selected)
      scope.where("date > ?", @selected).minimum(:date) ||
        scope.where("date >= ?", @today).minimum(:date) || scope.minimum(:date)
    end
end
