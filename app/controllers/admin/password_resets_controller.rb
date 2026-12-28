# Lets users who have forgotten their password choose a new one, by a link
# emailed to them. Only while "user.allow_password_reset?" is on.
class Admin::PasswordResetsController < ApplicationController
  skip_login_required
  skip_before_action :set_standard_body_style
  before_action :require_password_reset
  before_action :load_user, only: [:edit, :update]
  before_action { expires_now }

  rate_limit to: 10, within: 3.minutes, only: :create, with: -> {
    flash[:error] = t("password_reset.too_many")
    redirect_to new_admin_password_reset_path, status: :see_other
  }

  def new
  end

  # Says the same whether or not there's such a user.
  def create
    User.for_password_reset(params[:username_or_email]).each do |user|
      UserMailer.password_reset(user, request.protocol).deliver_later
    end
    flash[:notice] = t("password_reset.sent")
    redirect_to login_path, status: :see_other
  end

  def edit
  end

  def update
    password = params.require(:user).permit(:password, :password_confirmation)
    @user.errors.add(:password, :blank) if password[:password].blank?
    if @user.errors.empty? && @user.update(password.reverse_merge(password_confirmation: ""))
      self.current_user = nil
      forget_current_user
      flash[:notice] = t("password_reset.changed")
      redirect_to login_path, status: :see_other
    else
      flash.now[:error] = t("password_reset.refused")
      render :edit, status: :unprocessable_entity
    end
  end

  private

  def require_password_reset
    redirect_to login_path unless User.password_reset_allowed?
  end

  def load_user
    @token = params[:token].to_s
    return if (@user = User.find_by_password_reset_token(@token))

    flash[:error] = t("password_reset.expired")
    redirect_to new_admin_password_reset_path, status: :see_other
  end
end
