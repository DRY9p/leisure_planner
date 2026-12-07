class IcsCalendar
  def initialize(events) = @events = events

  def to_ics
    stamp = Time.current.utc.strftime("%Y%m%dT%H%M%SZ")
    lines = %w[BEGIN:VCALENDAR VERSION:2.0 PRODID:-//CDiS//Schedule//RU CALSCALE:GREGORIAN METHOD:PUBLISH]
    @events.each { |e| lines.concat(vevent(e, stamp)) }
    (lines << "END:VCALENDAR").map { |l| fold(l) }.join("\r\n") + "\r\n"
  end

  private
    def vevent(e, stamp)
      starts = Time.zone.local(e.date.year, e.date.month, e.date.day, e.start_time.hour, e.start_time.min)
      ends   = starts + e.duration_minutes.minutes
      lines  = [ "BEGIN:VEVENT", "UID:event-#{e.id}@cdis", "DTSTAMP:#{stamp}",
                "DTSTART:#{starts.strftime('%Y%m%dT%H%M%S')}", "DTEND:#{ends.strftime('%Y%m%dT%H%M%S')}",
                "SUMMARY:#{esc(e.program.name)}", "LOCATION:#{esc("ЦДиС, #{e.location}")}",
                "DESCRIPTION:#{esc("#{e.program.description}\nСтоимость: #{e.price.zero? ? 'Бесплатно' : "#{e.price} ₽"} · Возраст: #{e.program.age_rating}")}" ]
      lines << "STATUS:CANCELLED" if e.cancelled?
      lines << "END:VEVENT"
    end

    # Экранирование по RFC 5545; CR вырезаем — защита от инъекции строк/заголовков
    def esc(text)
      text.to_s.delete("\r").gsub("\\", "\\\\\\\\").gsub(";", "\\;").gsub(",", "\\,").gsub("\n", "\\n")
    end

    def fold(line)  # перенос строк длиннее 75 октетов (кириллица — 2 байта)
      out, current = [], +""
      line.each_char do |ch|
        if current.bytesize + ch.bytesize > 73
          out << current
          current = +" "
        end
        current << ch
      end
      (out << current).join("\r\n")
    end
end
