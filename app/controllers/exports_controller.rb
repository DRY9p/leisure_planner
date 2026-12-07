class ExportsController < ApplicationController
  allow_unauthenticated_access

  def day
    date   = Date.strptime(params[:date], "%Y-%m-%d")
    events = Event.on(date).matching(category: params[:cat], q: params[:q]).order(:start_time)
    send_ics events, "cdis-#{date}.ics"
  rescue ArgumentError
    head :bad_request
  end

  def event
    event = Event.includes(:program).find(params[:id])
    send_ics [ event ], "cdis-#{event.date}-#{event.starts_hm.delete(':')}.ics"
  end

  private
    def send_ics(events, filename)
      send_data IcsCalendar.new(events).to_ics,
                type: "text/calendar; charset=utf-8", disposition: "attachment", filename: filename
    end
end
