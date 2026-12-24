require_relative "lib/radiant"

Gem::Specification.new do |s|
  s.name        = "radiant"
  s.version     = Radiant::Version.to_s
  s.platform    = Gem::Platform::RUBY
  s.authors     = ["Radiant CMS dev team"]
  s.email       = "radiant@radiantcms.org"
  s.homepage    = "http://radiantcms.org"
  s.summary     = "A no-fluff content management system designed for small teams."
  s.description = <<~TEXT
    Radiant is a simple and powerful publishing system designed for small teams.
    It is built with Rails and is similar to Textpattern or MovableType, but is
    a general purpose content management system, not merely a blogging engine.
  TEXT
  s.license     = "MIT"

  s.required_ruby_version = ">= 3.3"

  s.files = Dir.chdir(__dir__) do
    # Keep site-specific configuration and database files out of release gems.
    files = Dir[
      "{app,lib,public}/**/*", "public/.htaccess",
      "bin/{importmap,radiant,rails,rake}",
      "config/{application,boot,environment,importmap,preinitializer,routes}.rb",
      "config/environments/{development,production,test}.rb",
      "config/initializers/{rails_patch,string_extensions,tmp}.rb",
      "config/locales/{en,en_available_tags}.yml",
      "config/database.{db2,mysql,postgresql,sqlite,sqlserver}.yml",
      "config/{compass.config,cucumber.yml,storage.yml}",
      "db/migrate/*.rb", "db/{schema,seeds}.rb",
      "config.ru", "Rakefile", "{CHANGELOG,CONTRIBUTORS,INSTALL,LICENSE,README}.md"
    ]
    files.reject! do |file|
      file.start_with?("public/assets/", "public/stylesheets/admin/", "public/tmp/")
    end
    files.select { |file| File.file?(file) && !File.symlink?(file) }
  end
  s.bindir = "bin"
  s.executables = ["radiant"]
  s.require_paths = ["lib"]

  # Runtime dependencies, also used by the Gemfile through `gemspec`. The
  # database adapter and web server are left to each site.
  s.add_dependency "rails",           "~> 8.0"
  s.add_dependency "rails-i18n",      "~> 8.0"
  s.add_dependency "propshaft"
  s.add_dependency "importmap-rails"
  s.add_dependency "turbo-rails"
  s.add_dependency "stimulus-rails"
  s.add_dependency "bcrypt",          "~> 3.1"
  s.add_dependency "radius",          "~> 0.7"
  s.add_dependency "acts_as_tree"
  s.add_dependency "positioning",     "~> 0.5.1"
  s.add_dependency "RedCloth"
  s.add_dependency "will_paginate" # TODO: Remove after replacing with built-in pagination
  # Radiant::AdminUI and Radiant::ResourceResponses use OpenStruct, which
  # Ruby 4.0 no longer includes (radiant/radiant#484).
  s.add_dependency "ostruct"
end
