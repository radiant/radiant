# Radiant Extension API

Radiant extensions are standard Rails Engines that include
`Radiant::Extension`. They are packaged as gems and installed via
the Gemfile.

## Creating an Extension

Generate the scaffolding:

```bash
bin/rails generate radiant:extension my_feature
```

This creates a `radiant-my_feature/` directory with the standard
Rails Engine structure.

## Extension Structure

```
radiant-my_feature/
  app/
    controllers/
    models/
    views/
  config/
    routes.rb
  db/
    migrate/
  lib/
    radiant/
      my_feature.rb            # Entry point (required by Bundler)
      my_feature/
        engine.rb              # Engine class
  test/
  radiant-my_feature.gemspec
  Gemfile
  README.md
```

## Defining an Extension

The engine class inherits from `Rails::Engine` and includes
`Radiant::Extension`:

```ruby
# lib/radiant/my_feature/engine.rb
module Radiant
  module MyFeature
    class Engine < Rails::Engine
      include Radiant::Extension

      extension_name "My Feature"
      description    "Adds a useful feature to Radiant"
      version        "1.0.0"
      url            "https://github.com/example/radiant-my_feature"

      nav "Content" do |tab|
        tab.add_item "My Feature", "/admin/my_feature"
      end
    end
  end
end
```

The engine must inherit from `Rails::Engine` itself, not from another
engine class: Rails only loads direct subclasses of `Rails::Engine`, so
an extension built on a subclass would never have its models, routes or
migrations loaded. Including `Radiant::Extension` in any other class
raises an `ArgumentError`.

The entry point file loads the engine:

```ruby
# lib/radiant/my_feature.rb
require "radiant/my_feature/engine"
```

## Migrating an Existing Extension

Change the extension class declaration from `class Engine < Radiant::Extension`
to `class Engine < Rails::Engine`, then add `include Radiant::Extension`
inside the class. Keep the existing engine namespace, entry-point require,
metadata and `nav` blocks. Keeping the engine name also preserves the migration
task namespace. Leave models, routes and migrations in their Rails engine
directories.

The Rails 8 host application provides Radiant and Rails through its Gemfile.
If an older extension gemspec declares a dependency on the published
`radiant` gem, remove that dependency when migrating to this host. The
published gemspec targets an earlier Rails version.

## Metadata Methods

| Method           | Description                          |
|------------------|--------------------------------------|
| `extension_name` | Display name (defaults to class name)|
| `description`    | Short description of the extension   |
| `version`        | Version string                       |
| `url`            | URL for more information             |

## Admin Navigation

Register navigation items using the `nav` class method:

```ruby
# Add to an existing tab
nav "Content" do |tab|
  tab.add_item "Archives", "/admin/archives"
end

# Add a new tab
nav "Reports" do |tab|
  tab.add_item "Page Views", "/admin/reports/page_views"
end

# Control tab position
nav "Reports", before: "Settings" do |tab|
  tab.add_item "Analytics", "/admin/analytics"
end
```

## Routes

Define routes in the engine's `config/routes.rb`. Radiant checks engine routes
before its catch-all page route.

```ruby
Rails.application.routes.draw do
  namespace :admin do
    resources :archives
  end
end
```

## Migrations

Place migrations in `db/migrate/`. Install them in the host app:

```bash
bin/rails radiant_my_feature_engine:install:migrations
bin/rails db:migrate
```

## Radius Tags

Add Radius tags by including `Radiant::Taggable` in your models
or by reopening the `Page` class:

```ruby
# In an initializer or the engine's config
Page.class_eval do
  tag "archive:list" do |tag|
    # tag implementation
  end
end
```

## Page Types

Define custom page types as models that inherit from `Page`:

```ruby
# app/models/archive_page.rb
class ArchivePage < Page
  def find_by_url(url, live = true, clean = false)
    # Custom URL handling
  end
end
```

Page types are automatically discovered via Rails autoloading.

## Installing an Extension

Add the gem to your Gemfile:

```ruby
gem "radiant-my_feature"
```

Run `bundle install`, copy migrations, and migrate:

```bash
bundle install
bin/rails radiant_my_feature_engine:install:migrations
bin/rails db:migrate
```

The extension's admin navigation, routes, models, and views are
all loaded automatically by Rails Engine conventions.

## Listing Installed Extensions

Visit `/admin/extensions` in the admin UI, or programmatically:

```ruby
Radiant::Extension.extensions
```
