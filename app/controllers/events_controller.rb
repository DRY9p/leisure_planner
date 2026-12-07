class EventsController < ApplicationController
  include AdminAccess
  before_action :set_event, only: %i[edit update destroy]

  def new
    program = Program.find_by(id: params[:program_id]) || Program.ordered.first
    return redirect_to(programs_path, alert: "Сначала создайте программу") unless program

    date = Date.strptime(params[:date].to_s, "%Y-%m-%d") rescue Date.current
    @event = Event.new(program: program, date: date, start_time: "18:00",
                       duration_minutes: program.duration_minutes, price: program.price, location: program.location)
  end

  def edit
  end

  def create
    @event = Event.new(event_params)
    if @event.save
      respond_to do |format|
        format.turbo_stream { render_saved(create_notice, root_path(date: @event.date)) }
        format.html { redirect_to root_path(date: @event.date), notice: create_notice }
      end
    else
      render :new, status: :unprocessable_entity
    end
  end

  def update
    if @event.update(event_params)
      respond_to do |format|
        format.turbo_stream { render_saved("Изменения сохранены", root_path(date: @event.date)) }
        format.html { redirect_to root_path(date: @event.date), notice: "Изменения сохранены" }
      end
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    name = @event.program.name

    @event.destroy   # dependent: :destroy удалит мероприятия (как в оригинале)
    respond_to do |format|
      format.turbo_stream { render_saved("Мероприятие #{name} удалено", root_path(date: @event.date)) }
      format.html { redirect_to root_path(date: @event.date), notice: "Мероприятие #{name} удалено" }
    end
  end

  private
    def set_event = @event = Event.find(params[:id])

    def event_params
      attrs = params.require(:event).permit(:program_id, :date, :start_time, :duration_minutes,
                                            :location, :price, :cancelled, :free)
      attrs[:price] = 0 if attrs.delete(:free) == "1"
      attrs
    end

    def create_notice(base = "Мероприятие добавлено в расписание")
      overlap = Event.overlapping(@event).includes(:program).first
      overlap ? "#{base}. Внимание: пересечение по площадке с «#{overlap.program.name}» в #{overlap.starts_hm}" : base
    end
end
