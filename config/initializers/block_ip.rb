# config/initializers/block_ip.rb
require "ipaddr"

class BlockIpMiddleware
  # ─── Настройки ────────────────────────────────────────────────
  REQUEST_LIMIT  = 60       # максимум запросов...
  REQUEST_WINDOW = 60       # ...за это количество секунд
  BAN_TIME       = 33_600   # бан за флуд (33 600 с = 9 ч 20 мин; для 1 часа поставьте 3600)

  STRIKE_LIMIT   = 5        # столько обращений к "плохим" путям...
  STRIKE_WINDOW  = 600      # ...за 10 минут -> бан
  STRIKE_BAN     = 86_400   # бан за сканирование — сутки

  NOT_FOUND_LIMIT  = 12     # столько 404...
  NOT_FOUND_WINDOW = 60     # ...за минуту -> бан (ловит неизвестные словари)
  NOT_FOUND_BAN    = 3600   # бан за 404-флуд — 1 час

  MAX_PATH_LENGTH = 1024    # путь длиннее — страйк (зонды NemesIIS ~1.5–2 КБ);
  # query string сюда не входит, длинные фильтры не заденет

  CLEANUP_EVERY  = 300      # чистка памяти раз в 5 минут

  # Свои IP — чтобы не забанить себя (добавьте свой внешний IP!)
  WHITELIST = %w[127.0.0.1 ::1].freeze

  # ─── Ручной бан ───────────────────────────────────────────────
  # Одиночные IP и подсети в CIDR-нотации, IPv4 и IPv6.
  # Проверяется до всех счётчиков; WHITELIST всегда имеет приоритет.
  # После правки массива нужен перезапуск сервера.
  MANUAL_BANS = %w[
    45.92.229.246
    45.8.19.1
    45.148.65.23
    45.130.83.0/24
    173.239.211.0/24
    85.203.47.0/24
    20.14.168.166
    146.190.63.48
    205.210.31.105
    161.35.14.28
  ].freeze

  # Компилируем один раз при загрузке. Опечатка в адресе уронит старт —
  # это намеренно: ошибка в бан-листе не должна остаться незамеченной.
  MANUAL_BAN_NETS = MANUAL_BANS.map { |entry| IPAddr.new(entry) }.freeze

  BLOCKED_PATHS = [
    /phpunit/i,
    /openid-configuration/i,
    /\.php/i,
    /wp-admin/i,
    /wp-login/i,
    /\.env/i,
    /\.git/i,          # было /git/i — ловило ложные срабатывания
    %r{^/phpmyadmin}i,
    # %r{^/admin}i     # включайте, только если у вас нет своей админки

    # ── IIS / ASP.NET (NemesIIS CVE-2026-142748 и прочие зонды) ──
    /\.aspx?/i,        # .asp / .aspx / .aspx.js — в этом приложении их не существует
    /\.ashx/i,
    /\.axd/i,
    /winsxs/i,
    /aspnet_webadmin/i,
    /\([SAXF]\(/i,     # cookieless-токены ASP.NET: (S(, (X(, (A(, (F(
    /\.\.[\\?;]/,      # ..\  ..?  ..; — traversal-трюки
    %r{/\.{3,}/},      # /.../ и длиннее — multi-dot traversal
    # Unicode-кавычки и разделители строк: и закодированные, и раскодированные
    /(%E2%80%(A8|A9|9C|9D)|%EF%BC%82|[\u2028\u2029\u201C\u201D\uFF02])/i,

    # ── Отладка/служебные endpoint'ы чужих стеков ──
    %r{^/actuator(?:/|$)}i,          # Spring Boot Actuator
    %r{^/@vite/}i,                   # Vite dev-server internals
    %r{^/\.vscode/}i,                # IDE-конфиги
    %r{^/debug/default/}i,           # Yii2 debug-панель
    %r{^/_profiler/}i,               # Symfony profiler
    %r{^/__debug__/}i,               # Django debug toolbar
    %r{^/server-(?:status|info)$}i,  # Apache status/info

    # ── Конфиги, секреты, креды ──
    %r{^/\.aws/}i,
    %r{^/\.s3cfg$}i,
    %r{^/docker-compose\.ya?ml$}i,
    %r{^/(?:sftp|ssh)-config\.json$}i,
    %r{^/(?:laravel\.log|composer\.json)$}i,
    %r{^/env$}i,
    %r{^/(?:configs?|configuration|settings|secrets?|parameters|appsettings|env|environment|production|local)(?:\.[\w.-]+)?\.(?:json|ya?ml|ini|js|bak)$}i,
    %r{^/(?:mail|smtp|smtp_config|backup|db|database|credentials?)\.(?:json|ya?ml|ini|bak)$}i
  ].freeze

  # Эти запросы не считаем в лимите (ассеты, вебсокеты)
  SKIP_PATHS = %r{^/(assets|packs|vite-dev|rails/active_storage|cable)}

  # Эти 404 не считаем: браузерные авто-запросы и служебные файлы.
  # Иначе отсутствующий favicon/robots мог бы копить страйки у живых людей.
  NOT_FOUND_EXEMPT = %r{^/(favicon\.ico|robots\.txt|apple-touch-icon|site\.webmanifest|browserconfig\.xml|\.well-known/)}i

  # ─── Состояние (в памяти процесса) ────────────────────────────
  MUTEX        = Mutex.new
  REQUESTS     = {}   # ip => { start:, count: }
  STRIKES      = {}   # ip => { start:, count: }
  NOT_FOUNDS   = {}   # ip => { start:, count: }
  BANS         = {}   # ip => expires_at
  LAST_CLEANUP = { at: Time.now.to_f }

  def initialize(app)
    @app = app
  end

  def call(env)
    request = Rack::Request.new(env)
    ip      = client_ip(env, request)
    path    = request.path
    now     = Time.now.to_f

    # 1. Своих пропускаем всегда
    return @app.call(env) if WHITELIST.include?(ip)

    # 2. Ручной бан — разворачиваем сразу, без счётчиков и логов
    return forbidden("Blocked\n") if manually_banned?(ip)

    # 3. Уже в динамическом бане — разворачиваем сразу
    return forbidden("Blocked\n") if banned?(ip, now)

    # 4. Аномально длинный путь или путь сканера — страйк и 403
    if path.bytesize > MAX_PATH_LENGTH || BLOCKED_PATHS.any? { |re| path =~ re }
      strike!(ip, now)
      return forbidden
    end

    # 5. Ассеты не считаем в лимите
    return @app.call(env) if path =~ SKIP_PATHS

    # 6. Превысил частоту — бан
    if over_limit?(ip, now)
      ban!(ip, now + BAN_TIME)
      Rails.logger.warn("[BlockIp] BAN #{ip}: >#{REQUEST_LIMIT} req/#{REQUEST_WINDOW}s")
      return [ 429,
              { "Content-Type" => "text/plain", "Retry-After" => BAN_TIME.to_s },
              [ "Too Many Requests\n" ] ]
    end

    status, headers, body = @app.call(env)

    # 7. Считаем 404: неизвестные словари ловятся даже без сигнатур.
    #    Текущий запрос ещё отдаёт 404, со следующего — 403.
    record_not_found(ip, now) if status == 404 && path !~ NOT_FOUND_EXEMPT

    [ status, headers, body ]
  end

  private

  def manually_banned?(ip)
    addr = IPAddr.new(ip)
    MANUAL_BAN_NETS.any? { |net| net.family == addr.family && net.include?(addr) }
  rescue IPAddr::InvalidAddressError
    false # кривой/пустой ip — не падаем, отдаём на остальные проверки
  end

  def client_ip(env, request)
    # remote_ip корректно разбирает X-Forwarded-For с учётом trusted_proxies
    ActionDispatch::Request.new(env).remote_ip
  rescue ActionDispatch::RemoteIp::IpSpoofAttackError
    env["REMOTE_ADDR"]
  end

  def banned?(ip, now)
    MUTEX.synchronize do
      expires = BANS[ip]
      next false unless expires
      if expires < now
        BANS.delete(ip)
        false
      else
        true
      end
    end
  end

  def over_limit?(ip, now)
    MUTEX.synchronize do
      cleanup(now) # вызывается уже под мьютексом — повторно не локуем!
      rec = REQUESTS[ip]
      if rec.nil? || now - rec[:start] > REQUEST_WINDOW
        REQUESTS[ip] = { start: now, count: 1 }
        false
      else
        rec[:count] += 1
        rec[:count] > REQUEST_LIMIT
      end
    end
  end

  def strike!(ip, now)
    MUTEX.synchronize do
      rec = STRIKES[ip]
      if rec.nil? || now - rec[:start] > STRIKE_WINDOW
        STRIKES[ip] = { start: now, count: 1 }
      else
        rec[:count] += 1
      end

      if STRIKES[ip][:count] >= STRIKE_LIMIT
        BANS[ip] = now + STRIKE_BAN
        STRIKES.delete(ip)
        Rails.logger.warn("[BlockIp] BAN #{ip}: сканирование путей")
      end
    end
  end

  def record_not_found(ip, now)
    MUTEX.synchronize do
      rec = NOT_FOUNDS[ip]
      if rec.nil? || now - rec[:start] > NOT_FOUND_WINDOW
        NOT_FOUNDS[ip] = { start: now, count: 1 }
      else
        rec[:count] += 1
      end

      if NOT_FOUNDS[ip][:count] >= NOT_FOUND_LIMIT
        BANS[ip] = now + NOT_FOUND_BAN
        NOT_FOUNDS.delete(ip)
        Rails.logger.warn("[BlockIp] BAN #{ip}: #{NOT_FOUND_LIMIT}x404/#{NOT_FOUND_WINDOW}s")
      end
    end
  end

  def ban!(ip, expires_at)
    MUTEX.synchronize { BANS[ip] = expires_at }
  end

  # Чтобы память не текла от тысяч уникальных IP ботов
  def cleanup(now)
    return if now - LAST_CLEANUP[:at] < CLEANUP_EVERY
    LAST_CLEANUP[:at] = now
    REQUESTS.delete_if   { |_, r| now - r[:start] > REQUEST_WINDOW * 2 }
    STRIKES.delete_if    { |_, r| now - r[:start] > STRIKE_WINDOW * 2 }
    NOT_FOUNDS.delete_if { |_, r| now - r[:start] > NOT_FOUND_WINDOW * 2 }
    BANS.delete_if       { |_, expires| expires < now }
  end

  def forbidden(body = "Forbidden\n")
    [ 403, { "Content-Type" => "text/plain" }, [ body ] ]
  end
end

Rails.application.config.middleware.insert_before 0, BlockIpMiddleware
