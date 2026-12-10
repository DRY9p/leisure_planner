# config/initializers/block_ip.rb
class BlockIpMiddleware
  # ─── Настройки ────────────────────────────────────────────────
  REQUEST_LIMIT  = 60       # максимум запросов...
  REQUEST_WINDOW = 60       # ...за это количество секунд
  BAN_TIME       = 33600     # бан за флуд — 1 час

  STRIKE_LIMIT   = 5        # столько обращений к "плохим" путям...
  STRIKE_WINDOW  = 600      # ...за 10 минут -> бан
  STRIKE_BAN     = 86_400   # бан за сканирование — сутки

  CLEANUP_EVERY  = 300      # чистка памяти раз в 5 минут

  # Свои IP — чтобы не забанить себя (добавьте свой внешний IP!)
  WHITELIST = %w[127.0.0.1 ::1].freeze

  BLOCKED_PATHS = [
    /phpunit/i,
    /openid-configuration/i,
    /\.php/i,
    /wp-admin/i,
    /wp-login/i,
    /\.env/i,
    /\.git/i,          # было /git/i — ловило ложные срабатывания
    %r{^/phpmyadmin}i
    # %r{^/admin}i     # включайте, только если у вас нет своей админки
  ].freeze

  # Эти запросы не считаем в лимите (ассеты, вебсокеты)
  SKIP_PATHS = %r{^/(assets|packs|vite-dev|rails/active_storage|cable)}

  # ─── Состояние (в памяти процесса) ────────────────────────────
  MUTEX        = Mutex.new
  REQUESTS     = {}   # ip => { start:, count: }
  STRIKES      = {}   # ip => { start:, count: }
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

    # 2. Уже в бане — разворачиваем сразу
    return forbidden("Blocked\n") if banned?(ip, now)

    # 3. Путь сканера — страйк и 403
    if BLOCKED_PATHS.any? { |re| path =~ re }
      strike!(ip, now)
      return forbidden
    end

    # 4. Ассеты не计入 лимит
    return @app.call(env) if path =~ SKIP_PATHS

    # 5. Превысил частоту — бан
    if over_limit?(ip, now)
      ban!(ip, now + BAN_TIME)
      Rails.logger.warn("[BlockIp] BAN #{ip}: >#{REQUEST_LIMIT} req/#{REQUEST_WINDOW}s")
      return [ 429,
              { "Content-Type" => "text/plain", "Retry-After" => BAN_TIME.to_s },
              [ "Too Many Requests\n" ] ]
    end

    @app.call(env)
  end

  private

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

  def ban!(ip, expires_at)
    MUTEX.synchronize { BANS[ip] = expires_at }
  end

  # Чтобы память не текла от тысяч уникальных IP ботов
  def cleanup(now)
    return if now - LAST_CLEANUP[:at] < CLEANUP_EVERY
    LAST_CLEANUP[:at] = now
    REQUESTS.delete_if { |_, r| now - r[:start] > REQUEST_WINDOW * 2 }
    STRIKES.delete_if  { |_, r| now - r[:start] > STRIKE_WINDOW * 2 }
    BANS.delete_if     { |_, expires| expires < now }
  end

  def forbidden(body = "Forbidden\n")
    [ 403, { "Content-Type" => "text/plain" }, [ body ] ]
  end
end

Rails.application.config.middleware.insert_before 0, BlockIpMiddleware
