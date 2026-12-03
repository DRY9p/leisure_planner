class SessionsController < ApplicationController
  allow_unauthenticated_access only: %i[ new create ]
  rate_limit to: 10, within: 3.minutes, only: :create, with: -> { redirect_to new_session_path, alert: "Слишком много попыток. Попробуйте через 3 минуты." }

  def new
  end

  def create
    if user = User.authenticate_by(params.permit(:email_address, :password))
      start_new_session_for user
      notice = user.admin? ? "Вы вошли как администратор" : "Вы вошли как пользователь"
      redirect_to after_authentication_url, notice: notice
    else
      redirect_to new_session_path, alert: "Неверный email или пароль"
    end
  end

  def destroy
    terminate_session
    redirect_to new_session_path, status: :see_other
  end
end
