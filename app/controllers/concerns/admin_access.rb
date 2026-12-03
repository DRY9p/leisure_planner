module AdminAccess
  extend ActiveSupport::Concern

  included do
    before_action :require_admin
  end

  private
    def require_admin
      redirect_to root_path, alert: "Доступ только для администратора" unless Current.user&.admin?
    end
end
