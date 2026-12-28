require "test_helper"

class PasswordResetTest < ActionDispatch::IntegrationTest
  include ActionMailer::TestHelper

  setup do
    # The number of tries is kept in the cache.
    Rails.cache.clear
    Radiant::Config.initialize_cache
    Radiant::Config["user.allow_password_reset?"] = "1"
    Radiant::Config["site.host"] = "www.example.nz"
    @user = users(:existing)
  end

  def ask_for_link(who)
    ActionMailer::Base.deliveries.clear
    perform_enqueued_jobs { post admin_password_reset_path, params: {username_or_email: who} }
    ActionMailer::Base.deliveries
  end

  def token_in(email) = Rack::Utils.parse_query(URI(email.body.to_s[%r{https?://\S+}]).query)["token"]

  def choose(password, token:, confirmation: password)
    patch admin_password_reset_path, params: {token: token, user: {password: password, password_confirmation: confirmation}}
  end

  test "from the login page to a new password" do
    get login_path
    assert_select "a[href='#{new_admin_password_reset_path}']", "Forgotten your password?"
    get new_admin_password_reset_path
    assert_response :success

    email = ask_for_link("existing").sole
    assert_redirected_to login_path
    assert_equal ["existing@example.com"], email.to
    assert_equal ["noreply@www.example.nz"], email.from
    assert_equal "Radiant CMS: choose a new password", email.subject
    assert_includes email.body.to_s, "Your username is existing."

    token = token_in(email)
    get edit_admin_password_reset_path(token: token)
    assert_response :success
    assert_match "no-cache", response.headers["Cache-Control"]

    choose "kowhai-tree", token: token
    assert_redirected_to login_path
    assert_nil User.authenticate("existing", "password")
    post login_post_path, params: {username_or_email: "existing", password: "kowhai-tree"}
    assert_redirected_to welcome_path

    choose "another-one", token: token
    assert_redirected_to new_admin_password_reset_path, "a link works once"
    assert User.authenticate("existing", "kowhai-tree")
  end

  test "a new password signs out whoever is signed in with the old one" do
    login_as :existing
    get admin_pages_path
    assert_response :success
    open_session { _1.patch admin_password_reset_path, params: {token: @user.password_reset_token, user: {password: "kowhai-tree", password_confirmation: "kowhai-tree"}} }
    get admin_pages_path
    assert_redirected_to login_path
  end

  test "by email address, and every user who has it" do
    users(:another).update!(email: @user.email)
    assert_equal ["another", "existing"], ask_for_link(" existing@example.com ").map { _1.body.to_s[/username is (\w+)/, 1] }.sort
  end

  test "the answer doesn't tell who is a user" do
    answers = ["existing", "nobody", "designer", ""].map do |who| # designer has no email address
      sent = ask_for_link(who)
      assert_equal (who == "existing" ? 1 : 0), sent.size, who
      [response.status, response.location, flash[:notice]]
    end
    assert_equal 1, answers.uniq.size
  end

  test "links run out, and can't be made up" do
    token = token_in(ask_for_link("existing").sole)
    remember = @user.generate_token_for(:remember_me)
    travel 16.minutes do
      get edit_admin_password_reset_path(token: token)
      assert_redirected_to new_admin_password_reset_path
      choose "kowhai-tree", token: token
    end
    [remember, "nonsense", "", @user.id.to_s].each { choose "kowhai-tree", token: _1 }
    assert User.authenticate("existing", "password")
  end

  test "a password that won't do is refused, and the link still works" do
    token = token_in(ask_for_link("existing").sole)
    [["", ""], ["abc", "abc"], ["kowhai-tree", "kowhai-three"], ["kowhai-tree", ""]].each do |password, confirmation|
      choose password, token: token, confirmation: confirmation
      assert_response :unprocessable_entity
      assert_select "#error", /at least 5 characters/
      assert_select "body.single_form:not(.reversed)"
      assert_select "input[name=token][value='#{token}']"
    end
    patch admin_password_reset_path, params: {token: token, user: {password: "kowhai-tree"}}
    assert_response :unprocessable_entity
    assert User.authenticate("existing", "password")
    patch admin_password_reset_path, params: {token: token, user: {password: "kowhai-tree", password_confirmation: "kowhai-tree", admin: "1"}}
    assert User.authenticate("existing", "kowhai-tree")
    assert_not @user.reload.admin?
  end

  test "the link's address comes from the settings, not the request" do
    host! "evil.example.org"
    assert_includes ask_for_link("existing").sole.body.to_s, "http://www.example.nz/admin/password_reset/edit?token="
    { "https://www.example.nz/" => "www.example.nz", "localhost:3000" => "localhost:3000", " " => "", nil => "" }.each do |setting, host|
      Radiant::Config["site.host"] = setting
      assert_equal host, User.password_reset_host
    end
  end

  test "it's off unless it's allowed and the site has an address" do
    [["0", "www.example.nz"], ["1", ""]].each do |allowed, host|
      Radiant::Config["user.allow_password_reset?"] = allowed
      Radiant::Config["site.host"] = host
      get login_path
      assert_select ".forgot_password", 0
      get new_admin_password_reset_path
      assert_redirected_to login_path
      assert_empty ask_for_link("existing")
      choose "kowhai-tree", token: @user.password_reset_token
      assert User.authenticate("existing", "password")
    end
    Radiant::Config.where(key: "user.allow_password_reset?").delete_all
    Radiant::Config.initialize_cache
    assert_not User.password_reset_allowed?
  end

  test "only so many tries" do
    10.times { ask_for_link("nobody") }
    assert_redirected_to login_path
    assert_empty ask_for_link("existing")
    assert_redirected_to new_admin_password_reset_path
  end

  test "passwords and links stay out of the log" do
    log = StringIO.new
    logger = ActiveSupport::Logger.new(log)
    token = @user.password_reset_token
    Rails.logger.broadcast_to(logger)
    get edit_admin_password_reset_path(token: token)
    choose "kowhai-tree", token: token
    assert_includes log.string, "password_reset"
    assert_not_includes log.string, "kowhai-tree"
    assert_not_includes log.string, token
  ensure
    Rails.logger.stop_broadcasting_to(logger)
  end
end
