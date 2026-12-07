class ApplicationController < ActionController::Base
  include Authentication

  helper_method :admin?
  def admin? = authenticated? && Current.user.admin?

  private

    def render_saved(message, path)
      render turbo_stream: [
        turbo_stream.update("modal", ""),
        turbo_stream.append("toasts", partial: "shared/toast", locals: { message: message, kind: "ok" }),
        turbo_stream.action(:navigate, path)
      ]
    end
end
