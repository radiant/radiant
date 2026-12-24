require "test_helper"

# Admin forms need the form's authenticity token. The check comes before
# the sign-in check: after it, the default strategy only emptied the
# session, and the request went through as the user already found.
class ForgeryProtectionTest < ActionDispatch::IntegrationTest
  setup do
    @protection = ActionController::Base.allow_forgery_protection
    ActionController::Base.allow_forgery_protection = true
    login_as :admin
  end

  teardown { ActionController::Base.allow_forgery_protection = @protection }

  test "an admin form without the token is refused" do
    patch admin_user_path(users(:existing)), params: { user: { admin: "1" } }
    assert_response :unprocessable_entity
    assert_not users(:existing).reload.admin?
  end

  test "an admin form with its token is saved" do
    get edit_admin_user_path(users(:existing))
    token = css_select("form input[name=authenticity_token]").first["value"]
    patch admin_user_path(users(:existing)), params: { user: { name: "Existing Two" }, authenticity_token: token }
    assert_redirected_to admin_users_path
    assert_equal "Existing Two", users(:existing).reload.name
  end

  test "signing in doesn't need a token, as before" do
    logout
    post login_post_path, params: { username_or_email: "existing", password: "password" }
    assert_redirected_to welcome_path
  end
end
