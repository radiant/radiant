# How many items a page of an admin list shows. Left blank, it's what the list
# declares with paginate_models, or 50.
Rails.application.config.to_prepare do
  Radiant::Config.definitions["admin.pagination.per_page"] = Radiant::Config::Definition.new(
    type: :integer,
    validate_with: lambda { |setting|
      number = Integer(setting.value, exception: false)
      setting.errors.add :value, :not_positive if number && number < 1
    }
  )
end
