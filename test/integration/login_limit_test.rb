require "test_helper"

class LoginLimitTest < ActionDispatch::IntegrationTest
  # Logins aren't counted in the other tests (see config/environments/test.rb).
  setup do
    counts = ActiveSupport::Cache::MemoryStore.new
    Admin::WelcomeController.cache_store.define_singleton_method(:increment) { |*args, **options| counts.increment(*args, **options) }
  end
  teardown { Admin::WelcomeController.cache_store.singleton_class.remove_method(:increment) }

  test "after ten attempts, even the right password has to wait" do
    10.times { log_in password: "wrong" }
    assert_response :unprocessable_entity

    log_in
    assert_response :too_many_requests
    assert_select "#error", /Too many attempts/
    assert_select "input[name=username_or_email][value=existing]"
    get admin_pages_path
    assert_redirected_to login_path

    travel 3.minutes + 1.second
    log_in
    assert_redirected_to admin_pages_path
  end

  test "waiting isn't made longer by trying again" do
    10.times { log_in password: "wrong" }
    travel 2.minutes
    log_in
    assert_response :too_many_requests
    travel 61.seconds
    log_in
    assert_redirected_to welcome_path
  end

  test "attempts from somewhere else aren't counted together" do
    11.times { log_in password: "wrong" }
    assert_response :too_many_requests
    log_in from: "203.0.113.9"
    assert_redirected_to welcome_path
  end

  test "opening the login page isn't an attempt" do
    12.times { get login_path }
    assert_response :success
  end

  private
    def log_in(password: "password", from: "203.0.113.8")
      post login_post_path, params: { username_or_email: "existing", password: password },
        headers: { "REMOTE_ADDR" => from }
    end
end
