source "https://rubygems.org"

# Radiant's own dependencies are in radiant.gemspec, so that sites and
# extensions can depend on the radiant gem.
gemspec

# Used when Radiant runs as its own site, and in development and tests.
gem "sqlite3"
gem "puma"

group :development, :test do
  gem "debug"
end
