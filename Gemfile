source "https://rubygems.org"

gem "rails", "~> 8.0"
gem "propshaft"
gem "importmap-rails"
gem "turbo-rails"
gem "stimulus-rails"
gem "sqlite3"
gem "puma"
gem "bcrypt", "~> 3.1"

# Radiant-specific dependencies
gem "radius", "~> 0.7"
gem "acts_as_tree"
gem "RedCloth"
gem "will_paginate" # TODO: Remove after replacing with built-in pagination
# Radiant::AdminUI and Radiant::ResourceResponses use OpenStruct, which
# Ruby 4.0 no longer includes.
gem "ostruct"

group :development, :test do
  gem "debug"
end
