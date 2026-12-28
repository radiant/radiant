require_relative "boot"

require "active_record/railtie"
require "action_controller/railtie"
require "action_view/railtie"
require "action_mailer/railtie"
require "active_job/railtie"
require "active_storage/engine"
require "rails/test_unit/railtie"

# Loaded before the gems, so that extension gems can include
# Radiant::Extension when Bundler loads them. Not autoloaded, so the list of
# extensions it keeps survives code reloading in development.
require_relative "../lib/radiant/extension"

Bundler.require(*Rails.groups)

# Radiant's own dependencies, from radiant.gemspec. Bundler.require only
# loads the gems a Gemfile names, so a site or extension that depends on the
# radiant gem wouldn't load these otherwise.
%w[
  propshaft importmap-rails turbo-rails stimulus-rails bcrypt
  radius acts_as_tree positioning RedCloth will_paginate rails-i18n
].each { |name| require name }

require_relative "../lib/radiant"

module Radiant
  class Application < Rails::Application
    config.load_defaults 8.0

    config.time_zone = "UTC"
    config.i18n.fallbacks = [:en]

    # Kept out of the log: any parameter with one of these in its name.
    config.filter_parameters += %i[passw secret token]

    # Autoload lib directory
    config.autoload_paths << Rails.root.join("lib")
    config.eager_load_paths << Rails.root.join("lib")

    # Zeitwerk inflection overrides for non-standard acronyms
    initializer "radiant.inflections", before: "zeitwerk.eager_load" do
      Rails.autoloaders.each do |autoloader|
        autoloader.inflector.inflect(
          "admin_ui" => "AdminUI"
        )
        autoloader.ignore(
          Rails.root.join("lib/radiant/extension.rb"),
          Rails.root.join("lib/generators"),
          Rails.root.join("lib/plugins")
        )
      end
    end

    # Add each extension's admin navigation, once AdminUI is available, and
    # again after each code reload in development, which rebuilds AdminUI.
    config.to_prepare do
      Radiant::Extension.activate_extensions
    end

    # Match CMS pages after the host and extension routes. Not splitting off a
    # format keeps the whole address, so a page can be called feed.xml.
    initializer "radiant.page_route" do |app|
      app.routes.append do
        get "*url", to: "site#show_page", format: false,
                    constraints: ->(request) { !request.path.start_with?("#{ActiveStorage.routes_prefix}/") }
      end
    end

    # Load plugins that monkey-patch core classes (must happen before autoloading)
    config.before_initialize do
      require Rails.root.join("lib/plugins/active_record_extensions/lib/active_record_extensions")
    end
  end
end
