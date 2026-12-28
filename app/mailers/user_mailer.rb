class UserMailer < ActionMailer::Base
  def self.sender
    default[:from] || "noreply@#{User.password_reset_host.sub(/:\d+\z/, "")}"
  end

  def password_reset(user, protocol)
    I18n.with_locale(user.locale.presence || I18n.locale) do
      @user = user
      @url = edit_admin_password_reset_url(token: user.password_reset_token, host: User.password_reset_host, protocol: protocol)
      mail to: user.email, from: self.class.sender, subject: t("password_reset.subject", site: Radiant::Config["admin.title"].presence || "Radiant CMS")
    end
  end
end
