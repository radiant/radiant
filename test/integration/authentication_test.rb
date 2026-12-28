require "test_helper"

class AuthenticationTest < ActionDispatch::IntegrationTest
  test "login with valid credentials" do
    get login_path
    assert_response :success

    post login_post_path, params: {username_or_email: "existing", password: "password"}
    assert_redirected_to welcome_path
    follow_redirect!
    assert_redirected_to admin_pages_path
  end

  test "login with invalid credentials" do
    post login_post_path, params: {username_or_email: "existing", password: "wrong"}
    assert_response :unprocessable_entity, "an error status, so Turbo shows the form with the message"
    assert flash[:error].present?
  end

  test "login with email" do
    post login_post_path, params: {username_or_email: "existing@example.com", password: "password"}
    assert_redirected_to welcome_path
  end

  test "logout" do
    login_as :existing
    get logout_path
    assert_redirected_to login_path

    get admin_pages_path
    assert_redirected_to login_path
  end

  test "somebody remembered is still signed in after closing the browser" do
    sign_in_and_close_the_browser(remember_me: "1")
    get admin_pages_path
    assert_response :success

    travel 13.days
    get admin_pages_path
    assert_response :success

    travel 2.days
    cookies[Authentication::REMEMBER_ME.to_s] = @remembered # as a browser would have dropped it
    get admin_pages_path
    assert_redirected_to login_path
  end

  test "somebody who didn't ask isn't remembered" do
    sign_in_and_close_the_browser
    assert_nil @remembered
    get admin_pages_path
    assert_redirected_to login_path
  end

  test "being remembered ends with the password, the user, or logging out" do
    sign_in_and_close_the_browser(remember_me: "1")
    users(:existing).update!(password: "changed-it", password_confirmation: "changed-it")
    get admin_pages_path
    assert_redirected_to login_path

    sign_in_and_close_the_browser(password: "changed-it", remember_me: "1")
    get logout_path
    assert cookies[Authentication::REMEMBER_ME.to_s].blank?
    get admin_pages_path
    assert_redirected_to login_path

    sign_in_and_close_the_browser(password: "changed-it", remember_me: "1")
    users(:existing).destroy
    get admin_pages_path
    assert_redirected_to login_path
  end

  test "the remember me cookie can't be read by scripts or made up" do
    post login_post_path, params: {username_or_email: "existing", password: "password", remember_me: "1"}
    cookie = Array(response.headers["Set-Cookie"]).flat_map { _1.split("
") }.find { _1.start_with?(Authentication::REMEMBER_ME.to_s) }
    assert_match(/httponly/i, cookie)
    assert_match(/samesite=lax/i, cookie)
    assert_match(/expires=/i, cookie)
    assert_no_match(/secure/i, cookie, "this request isn't https")

    reset!
    [users(:existing).generate_token_for(:remember_me), "nonsense", ""].each do |made_up|
      cookies[Authentication::REMEMBER_ME.to_s] = made_up
      get admin_pages_path
      assert_redirected_to login_path
    end
  end

  test "being remembered lasts as long as the setting says" do
    Radiant::Config["user.remember_me_days"] = "30"
    sign_in_and_close_the_browser(remember_me: "1")
    travel 29.days
    get admin_pages_path
    assert_response :success

    Radiant::Config["user.remember_me_days"] = "7"
    get admin_pages_path
    assert_redirected_to login_path, "made shorter, it's so for those remembered already"
  end

  test "0 turns remembering off, for everybody" do
    get login_path
    assert_select "#remember_me", 1
    sign_in_and_close_the_browser(remember_me: "1")
    Radiant::Config["user.remember_me_days"] = "0"
    get admin_pages_path
    assert_redirected_to login_path
    get login_path
    assert_select "#remember_me", 0
    sign_in_and_close_the_browser(remember_me: "1")
    assert @remembered.blank?
  end

  test "the site's pages set no cookies for somebody remembered" do
    sign_in_and_close_the_browser(remember_me: "1")
    get "/first"
    assert_response :success
    assert_match "public", response.headers["Cache-Control"]
    assert_nil response.headers["Set-Cookie"]
  end

  test "changing your password signs you out of every other browser, but not this one" do
    here, elsewhere, remembered = Array.new(3) { open_session }
    [here, elsewhere].each { _1.post login_post_path, params: {username_or_email: "admin", password: "password"} }
    remembered.post login_post_path, params: {username_or_email: "admin", password: "password", remember_me: "1"}
    signed_in = ->(browser) { browser.get(admin_pages_path) == 200 }
    assert [here, elsewhere, remembered].all?(&signed_in)

    here.put admin_preferences_path, params: {user: {name: "Renamed"}}
    assert [here, elsewhere, remembered].all?(&signed_in), "only a password does it"

    here.put admin_preferences_path, params: {user: {password: "kowhai-tree", password_confirmation: "kowhai-tree"}}
    assert_equal [true, false, false], [here, elsewhere, remembered].map(&signed_in)

    # And on the users page, for somebody who is remembered.
    elsewhere.post login_post_path, params: {username_or_email: "admin", password: "kowhai-tree", remember_me: "1"}
    elsewhere.put admin_user_path(users(:admin)), params: {user: {password: "rimu-tree", password_confirmation: "rimu-tree"}}
    assert_equal [false, true], [here, elsewhere].map(&signed_in)
    cookie = elsewhere.cookies[Authentication::REMEMBER_ME.to_s]
    elsewhere.reset!
    elsewhere.cookies[Authentication::REMEMBER_ME.to_s] = cookie
    assert signed_in.(elsewhere)
  end

  test "an administrator changing somebody's password signs them out, and only them" do
    admin, other = Array.new(2) { open_session }
    admin.post login_post_path, params: {username_or_email: "admin", password: "password"}
    other.post login_post_path, params: {username_or_email: "existing", password: "password"}
    admin.put admin_user_path(users(:existing)), params: {user: {password: "kowhai-tree", password_confirmation: "kowhai-tree"}}
    assert_equal 200, admin.get(admin_users_path)
    assert_equal 302, other.get(admin_pages_path)
  end

  def sign_in_and_close_the_browser(password: "password", **options)
    reset!
    post login_post_path, params: {username_or_email: "existing", password: password, **options}
    assert_redirected_to welcome_path
    @remembered = cookies[Authentication::REMEMBER_ME.to_s]
    reset!
    cookies[Authentication::REMEMBER_ME.to_s] = @remembered if @remembered
  end

  test "accessing protected page redirects to login" do
    get admin_pages_path
    assert_redirected_to login_path
  end

  test "admin can access admin-only sections" do
    login_as :admin
    get admin_users_path
    assert_response :success
  end

  test "non-admin cannot access admin-only sections" do
    login_as :existing
    get admin_users_path
    assert_redirected_to admin_pages_path
  end

  test "designer can access layout management" do
    login_as :designer
    get admin_layouts_path
    assert_response :success
  end

  test "non-designer cannot access layout management" do
    login_as :non_admin
    get admin_layouts_path
    assert_redirected_to admin_pages_path
  end

  test "each role can login successfully" do
    [:admin, :designer, :existing, :non_admin].each do |role|
      get logout_path rescue nil
      user = users(role)
      post login_post_path, params: {username_or_email: user.login, password: "password"}
      assert_redirected_to welcome_path, "#{role} should be able to login"
      follow_redirect!
    end
  end
end
