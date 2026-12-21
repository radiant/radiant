# Install Radiant as a standalone site

Use Ruby 3.3 or later with Bundler. Radiant uses Rails 8. The generated site
uses SQLite and Puma. Your platform may need a C compiler and Ruby development
headers to install native gem dependencies.

From a Radiant source checkout, build the gem and install it in a separate
gem directory:

```sh
build_dir=$(mktemp -d)
gem build radiant.gemspec --output "$build_dir/radiant.gem"
export GEM_HOME="$build_dir/gems"
export GEM_PATH="$GEM_HOME"
export PATH="$GEM_HOME/bin:$PATH"
gem install "$build_dir/radiant.gem" --no-document
gem install sqlite3 puma --no-document
```

From the directory where you want to keep your site, create a new
`my-site` directory and prepare its development database:

```sh
radiant new my-site
cd my-site
bundle install --local
RADIANT_ADMIN_PASSWORD='replace-with-your-own-password' bin/rails db:prepare
bin/rails server -b 127.0.0.1
```

Open http://127.0.0.1:3000/ to see the seeded homepage. Sign in at
http://127.0.0.1:3000/admin with login `admin` and the password you supplied.
If you omit `RADIANT_ADMIN_PASSWORD` on first setup, the seed password is
`radiant`. Keep the development server local.

The generator copies the application into the site directory and refuses
an existing destination. Keep the site files and the SQLite database for
subsequent runs. Run `bin/rails db:prepare` again to apply pending migrations.
Changing `RADIANT_ADMIN_PASSWORD` after setup leaves the existing password
in place. Use the admin interface to change it.

For production, set `RAILS_ENV=production` and a persistent
`SECRET_KEY_BASE`, provide `RADIANT_ADMIN_PASSWORD` when preparing a fresh
database, and run `bin/rails assets:precompile`. The production configuration
expects HTTPS. Keep the production SQLite file and the `storage/` directory
on persistent storage.
