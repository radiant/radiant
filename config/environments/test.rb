require "active_support/core_ext/integer/time"

Rails.application.configure do
  config.enable_reloading = false
  config.eager_load = false
  config.consider_all_requests_local = true
  config.action_controller.perform_caching = false

  # Tests log in many times a minute, so logins aren't counted. A test of the
  # limit counts them itself.
  config.action_controller.cache_store = :null_store
  config.action_controller.allow_forgery_protection = false
  config.active_support.deprecation = :stderr
  config.action_mailer.delivery_method = :test
  config.active_storage.service = :test
end
