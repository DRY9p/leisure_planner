# config/initializers/block_ip.rb
require "fileutils"

class BlockIpMiddleware
  # ─── Настройки лимитов ────────────────────────────────────────
  REQUEST_LIMIT  = 60
  REQUEST_WINDOW = 60
  BAN_TIME       = 3600

  STRIKE_LIMIT   = 5
  STRIKE_WINDOW  = 600
  STRIKE_BAN     = 86_400

  CLEANUP_EVERY  = 300

  # ─── Настройки логирования ────────────────────────────────────
  BAN_LOG_PATH      = Rails.root.join("log/bans.log").to_s
  BAN_LOG_SHIFT_AGE = 5                    # храним 5 архивных файлов
  BAN_LOG_SHIFT_SIZE = 10 * 1024 * 1024    # по 10 МБ каждый
  LOG_STRIKES       = true                 # писать каждое обращение к пути сканера
  LOG_BLOCKED_HITS  = true                 # писать повторные запросы забаненных
  ECHO_TO_RAILS_LOG = false                # дублировать баны ещё и в основной лог

  WHITELIST = %w[127.0.0.1 ::1].freeze

  BLOCKED_PATHS = [
    /phpunit/i,
    /openid-configuration/i,
    /\.php/i,
    /wp-admin/i,
    /wp-login/i,
    /\.env/i,
    /\.git/i,
    %r{^/phpmyadmin}i
    # %r{^/admin}i
  ].freeze

  SKIP_PATHS = %r{^/(assets|packs|vite-dev|rails/active_storage|cable)}

  # ─── Отдельный логгер банов ───────────────────────────────────
  FileUtils.mkdir_p(File.dirname(BAN_LOG_PATH))

  BAN_LOGGER = ::Logger.new(BAN_LOG_PATH, BAN_LOG_SHIFT_AGE, BAN_LOG_SHIFT_SIZE).tap do |l|
    l.level = ::Logger::INFO
    l.formatter = proc do |_severity, time, _progname, msg|
      "#{time.strftime('%Y-%m-%d %H:%M:%S')} #{msg}\n"
    end
  end

  # ─── Состояние ────────────────────────────────────────────────
  MUTEX        = Mutex.new
  REQUESTS     = {}
  STRIKES      = {}
  BANS         = {}
  LAST_CLEANUP = { at: Time.now.to_f }

  def initialize(app)
    @app = app
  end

  def call(env)
    request = Rack::Request.new(env)
    ip      = client_ip(env, request)
    path    = request.path
    now     = Time.now.to_f

    return @app.call(env) if WHITELIST.include?(ip)

    # 1. Уже забанен
    if (expires = banned_until(ip, now))
      if LOG_BLOCKED_HITS
        log_event("BLOCK", ip, "already_banned",
                  path: path, left: "#{(expires - now).to_i}s")
      end
      return forbidden("Blocked\n")
    end

    # 2. Путь сканера — страйк
    if BLOCKED_PATHS.any? { |re| path =~ re }
      count, banned = strike!(ip, now)

      if LOG_STRIKES
        log_event("STRIKE", ip, "scanner_path",
                  path: path, strike: "#{count}/#{STRIKE_LIMIT}", ua: request.user_agent)
      end

      if banned
        log_ban(ip, "scanner_paths",
                "#{count} обращений к путям сканеров за #{STRIKE_WINDOW}s",
                STRIKE_BAN, now, last_path: path, ua: request.user_agent)
      end

      return forbidden
    end

    return @app.call(env) if path =~ SKIP_PATHS

    # 3. Флуд
    count = register_request(ip, now)
    if count && count > REQUEST_LIMIT
      active = ban!(ip, now + BAN_TIME)
      log_ban(ip, "rate_limit",
              "#{count} запросов за #{REQUEST_WINDOW}s (лимит #{REQUEST_LIMIT})",
              BAN_TIME, now, last_path: path, active_bans: active, ua: request.user_agent)

      return [ 429,
              { "Content-Type" => "text/plain", "Retry-After" => BAN_TIME.to_s },
              [ "Too Many Requests\n" ] ]
    end

    @app.call(env)
  end

  private

  # ─── Логирование ──────────────────────────────────────────────
  def log_ban(ip, reason, detail, ttl, now, extra = {})
    log_event("BAN", ip, reason,
              { detail: detail, ttl: "#{ttl}s",
                until: Time.at(now + ttl).strftime("%Y-%m-%d %H:%M:%S") }.merge(extra))

    Rails.logger.warn("[BlockIp] BAN #{ip} (#{reason}): #{detail}") if ECHO_TO_RAILS_LOG
  end

  def log_event(kind, ip, reason, extra = {})
    parts = [ "[#{kind}]", "ip=#{ip}", "reason=#{reason}" ]
    extra.each do |k, v|
      next if v.nil? || v.to_s.empty?
      parts << "#{k}=#{v.to_s.inspect}"
    end
    BAN_LOGGER.info(parts.join(" "))
  rescue StandardError => e
    # логирование не должно ронять запрос
    Rails.logger.error("[BlockIp] не удалось записать в bans.log: #{e.class}: #{e.message}")
  end

  # ─── Работа с состоянием ──────────────────────────────────────
  def client_ip(env, request)
    ActionDispatch::Request.new(env).remote_ip
  rescue ActionDispatch::RemoteIp::IpSpoofAttackError
    env["REMOTE_ADDR"]
  end

  def banned_until(ip, now)
    MUTEX.synchronize do
      expires = BANS[ip]
      next nil unless expires
      if expires < now
        BANS.delete(ip)
        nil
      else
        expires
      end
    end
  end

  # возвращает счётчик запросов в текущем окне
  def register_request(ip, now)
    MUTEX.synchronize do
      cleanup(now)
      rec = REQUESTS[ip]
      if rec.nil? || now - rec[:start] > REQUEST_WINDOW
        REQUESTS[ip] = { start: now, count: 1 }
        1
      else
        rec[:count] += 1
      end
    end
  end

  # возвращает [счётчик_страйков, забанен_ли]
  def strike!(ip, now)
    MUTEX.synchronize do
      rec = STRIKES[ip]
      if rec.nil? || now - rec[:start] > STRIKE_WINDOW
        STRIKES[ip] = { start: now, count: 1 }
      else
        rec[:count] += 1
      end

      count = STRIKES[ip][:count]
      if count >= STRIKE_LIMIT
        BANS[ip] = now + STRIKE_BAN
        STRIKES.delete(ip)
        [ count, true ]
      else
        [ count, false ]
      end
    end
  end

  def ban!(ip, expires_at)
    MUTEX.synchronize do
      BANS[ip] = expires_at
      BANS.size
    end
  end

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
