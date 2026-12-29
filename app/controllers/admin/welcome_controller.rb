class Admin::WelcomeController < ApplicationController
  skip_login_required
  before_action :never_cache
  skip_before_action :verify_authenticity_token

  # Slows down guessing passwords. Counted by address, not by user, so that
  # nobody can keep somebody else out by getting their password wrong.
  rate_limit to: 10, within: 3.minutes, only: :login, if: -> { request.post? }, with: :too_many_tries

  def index
    redirect_to admin_pages_url
  end

  def login
    if request.post?
      @username_or_email = params[:username_or_email]
      user = User.authenticate(@username_or_email, params[:password])
      if user
        self.current_user = user
      else
        announce_invalid_user
      end
    end
    if current_user
      redirect_to (session[:return_to] || welcome_url)
      session[:return_to] = nil
    elsif request.post?
      # An error status, so Turbo shows the form again with the message.
      render status: :unprocessable_entity
    end
  end

  def logout
    self.current_user = nil
    reset_session
    announce_logged_out
    redirect_to login_url
  end

  private

    def never_cache
      expires_now
    end

    def announce_logged_out
      flash[:notice] = t('welcome_controller.logged_out')
    end

    def too_many_tries
      @username_or_email = params[:username_or_email]
      flash.now[:error] = t('welcome_controller.too_many_tries')
      render :login, status: :too_many_requests
    end

    def announce_invalid_user
      flash.now[:error] = t('welcome_controller.invalid_user')
    end

end
