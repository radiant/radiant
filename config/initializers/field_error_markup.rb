# A field with errors is wrapped as Radiant 1 wrapped it, with its first
# message beside it, which Radiant's admin stylesheet and extensions'
# stylesheets style; labels are left alone. Rails's default, a
# div.field_with_errors, breaks the forms' paragraphs. (Radiant 1 set this
# in config/environment.rb; the Rails 8 configuration rebuild dropped it.)
ActiveSupport.on_load(:action_view) do
  self.field_error_proc = proc do |html, instance|
    if html.to_s.include?("<label")
      html
    else
      message = ERB::Util.html_escape(Array(instance.error_message).first)
      %(<span class="error-with-field">#{html} <span class="error">#{message}</span></span>).html_safe
    end
  end
end
