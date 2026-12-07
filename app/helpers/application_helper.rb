module ApplicationHelper
  MONTHS     = %w[Январь Февраль Март Апрель Май Июнь Июль Август Сентябрь Октябрь Ноябрь Декабрь].freeze
  MONTHS_GEN = %w[января февраля марта апреля мая июня июля августа сентября октября ноября декабря].freeze
  MONTHS_LOC = %w[январе феврале марте апреле мае июне июле августе сентябре октябре ноябре декабре].freeze
  WEEKDAYS   = %w[понедельник вторник среда четверг пятница суббота воскресенье].freeze

  def icon(name)
    tag.svg(class: "ic", aria: { hidden: "true" }) { tag.use(href: "#i-#{name}") }
  end

  def ru_plural(n, forms)
    n = n.abs % 100
    d = n % 10
    return forms[2] if n > 10 && n < 20
    return forms[1] if d > 1 && d < 5
    return forms[0] if d == 1
    forms[2]
  end

  def fmt_price(price)
    price.to_i.zero? ? "Бесплатно" : "#{number_with_delimiter(price, delimiter: ' ')} ₽"
  end

  def month_nom(date) = MONTHS[date.month - 1]
  def month_gen(date) = MONTHS_GEN[date.month - 1]
  def month_loc(date) = MONTHS_LOC[date.month - 1]
  def weekday(date)   = WEEKDAYS[date.cwday - 1]

  # Подсветка поиска без raw/innerHTML — всё через автоэкранирование ERB
  def highlight(text, q)
    text = text.to_s
    return text if q.blank?
    idx = text.downcase.tr("ё", "е").index(q.downcase.tr("ё", "е"))
    return text unless idx
    safe_join([ text[0...idx], content_tag(:mark, text[idx, q.length]), text[(idx + q.length)..] ])
  end

  def cat_style(meta) = "--c:#{meta[:color]};--cs:#{meta[:soft]};--cd:#{meta[:deep]}"
end
