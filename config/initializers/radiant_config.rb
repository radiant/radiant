# TODO: Re-enable after Radiant::Config is modernized for Rails 8
# Radiant.config do |config|
#   config.define 'admin.title', default: "Radiant CMS"
#   ...
# end

# Settings core reads at runtime. Registering the definition gives the
# Settings screen a select box; db/seeds.rb stores the default, and
# Page.child_order falls back to position when the setting is missing.
Rails.application.config.to_prepare do
  Radiant::Config.definitions["defaults.page.child_order"] = Radiant::Config::Definition.new(
    default: "position",
    select_from: Page::CHILD_ORDERS,
    allow_blank: false
  )
end
