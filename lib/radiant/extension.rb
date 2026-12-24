module Radiant
  # Makes a Rails engine a Radiant extension. Extensions are standard Rails
  # engines (routes, models, controllers, views, migrations and assets all
  # work the normal Rails way) that include this module to register admin
  # navigation and describe themselves on the Extensions page:
  #
  #   class MyExtension < Rails::Engine
  #     include Radiant::Extension
  #
  #     extension_name "My Extension"
  #     description    "Does something useful"
  #     version        "1.0.0"
  #     url            "https://github.com/example/radiant-my-extension"
  #
  #     nav "Content" do |tab|
  #       tab.add_item "Things", "/admin/things"
  #     end
  #   end
  #
  # An extension must inherit from Rails::Engine itself: Rails only loads
  # direct subclasses of Rails::Engine as engines, so an extension built on
  # a subclass of it would never have its models, routes or migrations
  # loaded.
  module Extension
    extend ActiveSupport::Concern

    included do
      unless superclass == Rails::Engine
        raise ArgumentError, "#{name || self} must inherit from Rails::Engine to be a Radiant extension"
      end

      class_attribute :extension_config, instance_writer: false, default: {}
      Radiant::Extension.extensions << self unless Radiant::Extension.extensions.include?(self)
    end

    # Every extension, in the order they were loaded.
    def self.extensions
      @extensions ||= []
    end

    # Applies all deferred navigation registrations for all extensions.
    # Called once during app initialization after AdminUI is available, and
    # again after each code reload in development.
    def self.activate_extensions
      extensions.each(&:activate_navigation)
    end

    class_methods do
      # Metadata DSL methods. Called with a value to set, without to get.
      def extension_name(value = nil)
        if value
          extension_config_set(:extension_name, value)
        else
          extension_config_get(:extension_name) || default_extension_name
        end
      end

      def description(value = nil)
        value ? extension_config_set(:description, value) : extension_config_get(:description)
      end

      def version(value = nil)
        value ? extension_config_set(:version, value) : extension_config_get(:version)
      end

      def url(value = nil)
        value ? extension_config_set(:url, value) : extension_config_get(:url)
      end

      # Register admin navigation items. Called during class definition.
      #
      #   nav "Content" do |tab|
      #     tab.add_item "Archive", "/admin/archive"
      #   end
      #
      def nav(tab_name, options = {}, &block)
        nav_registrations << {tab_name: tab_name, options: options, block: block}
      end

      # Returns all navigation registrations for this extension.
      def nav_registrations
        @nav_registrations ||= []
      end

      # Applies this extension's navigation registrations to the admin UI.
      def activate_navigation
        admin = AdminUI.instance
        nav_registrations.each do |reg|
          tab = admin.nav[reg[:tab_name]]
          unless tab
            tab = AdminUI::NavTab.new(reg[:tab_name])
            opts = reg[:options]
            before = opts[:before]
            after = opts[:after]
            anchor_name = before || after
            anchor = admin.nav[anchor_name]
            if anchor
              index = admin.nav.index(anchor)
              index += 1 unless before
              admin.nav.insert(index, tab)
            else
              admin.nav << tab
            end
          end
          reg[:block]&.call(tab)
        end
      end

      private

      def extension_config_set(key, value)
        self.extension_config = extension_config.merge(key => value)
      end

      def extension_config_get(key)
        extension_config[key]
      end

      # Derives a display name from the class name.
      # Handles both conventions:
      #   MyFeatureExtension         => "My Feature"
      #   Radiant::MyFeature::Engine => "My Feature"
      def default_extension_name
        return "Unknown" unless name
        leaf = name.demodulize
        if leaf == "Engine"
          name.deconstantize.demodulize.titleize.presence || "Unknown"
        else
          leaf.chomp("Extension").titleize.presence || "Unknown"
        end
      end
    end
  end
end
