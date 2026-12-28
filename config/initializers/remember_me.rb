# How many days "Remember me" keeps somebody signed in; 0 is off. Blank is as
# User.remember_me_days says. Browsers keep no cookie much longer than a year.
Rails.application.config.to_prepare do
  Radiant::Config.definitions["user.remember_me_days"] = Radiant::Config::Definition.new(
    units: "days",
    validate_with: ->(setting) {
      setting.errors.add(:value, :not_days) unless setting.value.to_s.match?(/\A\d{1,3}\z/) && setting.value.to_i <= 365
    }
  )
end
