class ProgramsController < ApplicationController
  include AdminAccess
  before_action :set_program, only: %i[edit update destroy]

  def index
    @programs = Program.ordered.to_a
    @usage    = Event.group(:program_id).count
  end

  def new
    @program = Program.new(duration_minutes: 60, price: 0, location: Program::LOCATIONS.first)
  end

  def edit
  end

  def create
    @program = Program.new(program_params)
    if @program.save
      respond_to do |format|
        format.turbo_stream { render_saved("Программа создана", programs_path) }
        format.html { redirect_to programs_path, notice: "Программа создана" }
      end
    else
      render :new, status: :unprocessable_entity
    end
  end

  def update
    if @program.update(program_params)
      respond_to do |format|
        format.turbo_stream { render_saved("Программа обновлена — изменения применены ко всем мероприятиям", programs_path) }
        format.html { redirect_to programs_path, notice: "Программа обновлена" }
      end
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    @program.destroy   # dependent: :destroy удалит мероприятия (как в оригинале)
    respond_to do |format|
      format.turbo_stream { render_saved("Программа удалена", programs_path) }
      format.html { redirect_to programs_path, notice: "Программа удалена" }
    end
  end

  private
    def set_program = @program = Program.find(params[:id])

    def program_params
      attrs = params.require(:program).permit(:name, :category, :age_rating, :duration_minutes,
                                              :price, :location, :description, :free)
      attrs[:price] = 0 if attrs.delete(:free) == "1"
      attrs
    end
end
