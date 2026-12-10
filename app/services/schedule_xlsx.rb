class ScheduleXlsx
  HEADERS   = [ "Дата", "День недели", "Начало", "Окончание", "Программа", "Категория",
               "Возраст", "Площадка", "Длительность, мин", "Цена, ₽", "Статус", "Описание" ].freeze
  COL_KINDS = %i[date text text text text text text text text money text text].freeze
  COL_TYPES = %i[date string string string string string string string integer integer string string].freeze
  WIDTHS    = [ 12, 13, 8, 10, 42, 16, 8, 22, 17, 12, 14, 60 ].freeze

  def initialize(events:, from:, to:, generated_by:, per_month: false)
    @events       = events
    @from         = from
    @to           = to
    @generated_by = generated_by
    @per_month    = per_month
  end

  def to_xlsx
    package = Axlsx::Package.new
    build_styles(package.workbook)

    groups = @per_month ? @events.group_by { |e| e.date.beginning_of_month } : { nil => @events }
    groups.each do |month, events|
      name = month ? "#{ApplicationHelper::MONTHS[month.month - 1]} #{month.year}" : "Расписание"
      schedule_sheet(package.workbook, name, events)
    end
    summary_sheet(package.workbook)

    package.to_stream.read
  end

  private
    def build_styles(wb)
      kinds    = { date: { format_code: "dd.mm.yyyy" }, text: {}, money: { format_code: "# ##0" } }
      variants = { plain: {}, alt: { bg_color: "F0FDFA" },
                  cancelled: { bg_color: "FFE4E6", fg_color: "BE123C", strike: true } }
      @cell = {}
      kinds.each do |kind, kopts|
        variants.each do |variant, vopts|
          @cell[[ kind, variant ]] = wb.styles.add_style(**kopts.merge(vopts), alignment: { vertical: :top })
        end
      end
      @header = wb.styles.add_style(b: true, fg_color: "FFFFFF", bg_color: "0F766E",
                                    alignment: { horizontal: :center, vertical: :center, wrap_text: true })
      @title  = wb.styles.add_style(b: true, sz: 14, fg_color: "14532D")
    end

    def schedule_sheet(wb, name, events)
      wb.add_worksheet(name: name) do |sheet|
        sheet.add_row HEADERS, style: @header, height: 24
        events.each_with_index do |e, i|
          variant = e.cancelled? ? :cancelled : (i.odd? ? :alt : :plain)
          sheet.add_row row_values(e), types: COL_TYPES, style: COL_KINDS.map { |k| @cell[[ k, variant ]] }
        end
        sheet.column_widths(*WIDTHS)
        sheet.auto_filter = "A1:L#{events.size + 1}"
        sheet.sheet_view.pane do |pane|
          pane.top_left_cell = "A2"
          pane.state         = :frozen_split
          pane.y_split       = 1
          pane.active_pane   = :bottom_right
        end
      end
    end

    def row_values(e)
      [ e.date, ApplicationHelper::WEEKDAYS[e.date.cwday - 1], e.starts_hm, e.ends_hm,
       e.program.name, e.program.meta[:label], e.program.age_rating, e.location,
       e.duration_minutes, e.price, e.cancelled? ? "Отменено" : "Запланировано",
       e.program.description.to_s ]
    end

    def summary_sheet(wb)
      wb.add_worksheet(name: "Сводка") do |s|
        s.add_row [ "ЦДиС · экспорт расписания" ], style: @title
        s.add_row [ "Период", "#{@from.strftime('%d.%m.%Y')} — #{@to.strftime('%d.%m.%Y')}" ]
        s.add_row [ "Сформировано", Time.current.strftime("%d.%m.%Y %H:%M") ]
        s.add_row [ "Администратор", @generated_by ]
        s.add_row [ "Всего мероприятий", @events.size ]
        s.add_row [ "Отменено", @events.count(&:cancelled?) ]
        s.add_row [ "Бесплатных (активных)", @events.count { |e| !e.cancelled? && e.price.zero? } ]
        s.add_row []
        s.add_row [ "Категория", "Всего", "Отменено" ], style: @header
        Program::CATEGORIES.each do |key, meta|
          list = @events.select { |e| e.program.category == key }
          s.add_row [ meta[:label], list.size, list.count(&:cancelled?) ]
        end
        s.add_row []
        s.add_row [ "Площадка", "Всего", "Отменено" ], style: @header
        Program::LOCATIONS.each do |loc|
          list = @events.select { |e| e.location == loc }
          s.add_row [ loc, list.size, list.count(&:cancelled?) ]
        end
        s.column_widths 30, 14, 12
      end
    end
end
