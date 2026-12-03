class ApplicationController < ActionController::Base
  include Authentication

  helper_method :admin?
  def admin? = authenticated? && Current.user.admin?
end
