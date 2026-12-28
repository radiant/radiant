module Admin::ConfigurationHelper
  # Defines helper methods for use in the admin interface when displaying or editing configuration.

  # Renders the setting as label and value:
  #
  #   show_config("admin.title")
  #   => <label for="admin_title">Admin title<label><span id="admin_title">Radiant CMS</span>
  #
  def show_config(key, options={})
    setting = setting_for(key)
    setting.valid?
    domkey = key.gsub(/\W/, '_')
    html = +""
    html << content_tag(:label, t("config.#{key}").titlecase, :for => domkey)
    if setting.boolean?
      value = setting.checked? ? t('yes') : t('no')
      html << content_tag(:span, value, :id => domkey, :class => "#{value} #{options[:class]}")
    else
      value = setting.selected_value || config_display_value(setting)
      html << content_tag(:span, value, :id => domkey, :class => options[:class])
    end
    html << content_tag(:span, " #{t("units.#{setting.units}")}", :class => 'units') if setting.units
    html << content_tag(:span, " #{t('warning')}: #{setting.errors[:value].first}", :class => 'warning') if setting.errors[:value].present?
    html.html_safe
  end
  
  # Renders the setting as label and appropriate input field:
  #
  #   edit_setting("admin.title")
  #   => <label for="admin_title">Admin title<label><input type="text" name="config['admin.title']" id="admin_title" value="Radiant CMS" />
  #
  #   edit_config("defaults.page.status")
  #   => 
  #   <label for="defaults_page_status">Default page status<label>
  #   <select type="text" name="config['defaults.page.status']" id="defaults_page_status">
  #     <option value="Draft">Draft</option>
  #     ...
  #   </select>
  #
  #   edit_setting("user.allow_password_reset?")
  #   => <label for="user_allow_password_reset_">Admin title<label><input type="checkbox" name="config['user.allow_password_reset?']" id="user_allow_password_reset_" value="1" checked="checked" />
  #
  def edit_config(key, options={})
    setting = setting_for(key)
    domkey = key.gsub(/\W/, '_')
    name = "config[#{key}]"
    title = ERB::Util.html_escape(t("config.#{key}").titlecase)
    title << content_tag(:span, " (#{t("units.#{setting.units}")})", :class => 'units') if setting.units
    value = params[key.to_sym].nil? ? config_display_value(setting) : params[key.to_sym]
    html = +""
    if setting.boolean?
      html << hidden_field_tag(name, 0)
      html << check_box_tag(name, 1, value, :class => 'setting', :id => domkey)
      html << content_tag(:label, title, :class => 'checkbox', :for => domkey)
    elsif setting.selector?
      html << content_tag(:label, title, :for => domkey)
      html << select_tag(name, options_for_select(setting.definition.selection, value), :class => 'setting', :id => domkey)
    else
      html << content_tag(:label, title, :for => domkey)
      html << text_field_tag(name, value, :class => 'textbox', :id => domkey)
    end
    if setting.errors[:value].present?
      html << content_tag(:span, setting.errors[:value].first, :class => 'error')
      html = content_tag(:span, html.html_safe, :class => "error-with-field")
    end
    html.html_safe
  end
  
  def setting_for(key)
    @config ||= {}    # normally initialized in Admin::ConfigurationController
    @config[key] ||= Radiant::Config.find_or_create_by(key: key)
  end
  
  def config_display_value(setting)
    return Page.child_order if setting.key == "defaults.page.child_order"
    return User.remember_me_days if setting.key == "user.remember_me_days" && setting.value.blank?

    setting.value
  end
  private :config_display_value

  def definition_for(key)
    if setting = setting_for(key)
      setting.definition
    end
  end

end