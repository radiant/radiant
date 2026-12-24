class ApplicationController < ActionController::Base
  include Authentication

  # Checked before the sign-in check, and refused: the default, which empties
  # the session, would come after require_login has already found the user.
  protect_from_forgery with: :exception, prepend: true

  before_action :set_current_user
  before_action :set_timezone
  around_action :with_user_locale
  before_action :set_javascripts_and_stylesheets
  before_action :set_standard_body_style, :only => [:new, :edit, :update, :create]

  attr_accessor :cache
  attr_reader :pagination_parameters
  helper_method :pagination_parameters


  # helpers to include additional assets from actions or views
  helper_method :include_stylesheet, :include_javascript

  def include_stylesheet(sheet)
    @stylesheets << sheet
  end

  def include_javascript(script)
    # Skip legacy JS includes - assets no longer exist
  end

  def template_name
    case self.action_name
    when 'index'
      'index'
    when 'new','create'
      'new'
    when 'show'
      'show'
    when 'edit', 'update'
      'edit'
    when 'remove', 'destroy'
      'remove'
    else
      self.action_name
    end
  end

  rescue_from ActiveRecord::RecordNotFound, with: :not_found

  def not_found
    render template: "site/not_found", status: 404
  end

  private

    def set_current_user
      UserActionObserver.instance.current_user = current_user
    end

    def with_user_locale(&action)
      locale = current_user&.locale.presence ||
        Radiant::Config['defaults.locale'].presence ||
        Radiant::Config['default_locale'].presence ||
        :en

      I18n.with_locale(locale, &action)
    end

    def set_timezone
      tz = Radiant::Config['local.timezone']
      Time.zone = tz.present? ? tz : Time.zone_default
    end

    def set_javascripts_and_stylesheets
      @stylesheets ||= []
      @javascripts ||= []
    end

    def set_standard_body_style
      @body_classes ||= []
      @body_classes.concat(%w(reversed))
    end


end
