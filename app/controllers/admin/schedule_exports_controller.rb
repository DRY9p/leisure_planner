class Admin::ScheduleExportsController < ApplicationController
  include AdminAccess   # require_authentication (из ApplicationController) + require_admin

  MAX_PERIOD_DAYS = 366
  XLSX_MIME = "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"

  rate_limit to: 5, within: 1.minute, only: :download,
             with: -> { redirect_to root_path, alert: "Слишком много экспортов подряд. Подождите минуту." }

  def new
    @from = parse_date(params[:date_from]) || Date.current.beginning_of_month
    @to   = parse_date(params[:date_to])   || Date.current.end_of_month
  end

  def download
    from = parse_date(params[:date_from])
    to   = parse_date(params[:date_to])

    return redirect_to(root_path, alert: "Укажите корректные даты периода") unless from && to
    return redirect_to(root_path, alert: "Дата начала позже даты окончания") if to < from
    if (to - from).to_i + 1 > MAX_PERIOD_DAYS
      return redirect_to(root_path, alert: "Период слишком большой: максимум #{MAX_PERIOD_DAYS} дней")
    end

    # matching уже делает joins/includes(:program) и белый список категорий — N+1 нет
    events = Event.between(from..to).matching(category: params[:category]).order(:date, :start_time)
    events = events.where(cancelled: false) unless params[:include_cancelled] == "1"
    events = events.to_a

    return redirect_to(root_path, alert: "За выбранный период мероприятий нет") if events.empty?

    file = ScheduleXlsx.new(events: events, from: from, to: to,
                            generated_by: Current.user.email_address,
                            per_month: params[:per_month] == "1").to_xlsx

    send_data file, type: XLSX_MIME, disposition: "attachment",
              filename: "cdis-schedule-#{from.iso8601}-#{to.iso8601}.xlsx"
  end

  private
    def parse_date(value) = Date.strptime(value.to_s, "%Y-%m-%d") rescue nil
end
