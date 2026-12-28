module Authentication
  extend ActiveSupport::Concern

  included do
    before_action :require_login
    helper_method :current_user, :logged_in?
  end

  class_methods do
    def skip_login_required
      skip_before_action :require_login
    end

    def require_role(*roles, except: nil, only: nil, denied_url: nil, denied_message: "Access denied.")
      self.role_requirements ||= {}
      actions = Array(only)
      if actions.any?
        actions.each { |a| self.role_requirements[a.to_s] = roles }
      else
        self.role_requirements[:all] = roles
      end

      before_action(only: only, except: except) do
        unless current_user && roles.any? { |role| current_user.has_role?(role) }
          flash[:error] = denied_message
          respond_to do |format|
            format.html { redirect_to(denied_url || admin_pages_path) }
            format.any(:xml, :json) { head :forbidden }
          end
        end
      end
    end

    def role_requirements
      @role_requirements
    end

    def role_requirements=(val)
      @role_requirements = val
    end

    def user_has_access_to_action?(user, action)
      reqs = role_requirements
      return true unless reqs
      roles = reqs[action.to_s] || reqs[:all]
      return true unless roles
      roles.any? { |role| user.has_role?(role) }
    end
  end

  REMEMBER_ME = :radiant_remember_me

  private

  def current_user
    @current_user ||= find_current_user
  end

  def current_user=(user)
    @current_user = user
    session[:user_id] = user&.id
    session[:password_stamp] = user&.password_stamp
  end

  def logged_in?
    current_user.present?
  end

  def require_login
    return if current_user

    session[:return_to] = request.fullpath
    respond_to do |format|
      format.html { redirect_to login_url }
      format.any(:xml, :json) { request_http_basic_authentication }
    end
  end

  # Keeps the user signed in on this browser after it's closed, for as long as
  # the user.remember_me_days setting says.
  def remember_current_user
    return forget_current_user unless User.remember_me_days.positive?

    cookies.encrypted[REMEMBER_ME] = {
      value: [current_user.generate_token_for(:remember_me), Time.current.to_i],
      expires: User.remember_me_days.days,
      httponly: true, same_site: :lax, secure: request.ssl?
    }
  end

  def forget_current_user
    cookies.delete(REMEMBER_ME)
  end

  def find_current_user
    login_from_session || login_from_cookie || login_from_http
  end

  # Leaves the session alone, as the site's own pages come this way too, and
  # those can be kept by a cache.
  def login_from_cookie
    token, since = cookies.encrypted[REMEMBER_ME]
    # By the setting as it is now, in case it was made shorter, or 0.
    return unless token && since.to_i > User.remember_me_days.days.ago.to_i

    User.find_by_token_for(:remember_me, token)
  end

  # Only while the password is the one it was when they signed in, so that
  # changing it signs everybody else out.
  def login_from_session
    user = User.find_by(id: session[:user_id]) if session[:user_id]
    user if user && user.password_stamp == session[:password_stamp]
  end

  # For somebody who has changed their own password: on this browser they stay
  # signed in, and remembered if they were.
  def keep_signed_in(user)
    self.current_user = user
    remember_current_user if cookies[REMEMBER_ME].present?
  end

  def login_from_http
    if [Mime[:xml], Mime[:json]].include?(request.format)
      authenticate_with_http_basic do |login_or_email, password|
        User.authenticate(login_or_email, password)
      end
    end
  end
end
