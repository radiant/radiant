require "fileutils"
require "minitest/test"
require "rubygems"
require "tmpdir"

class GemPackagingTest < Minitest::Test
  def test_package_includes_application_files_and_excludes_local_artifacts
    source = File.expand_path("../..", __dir__)

    Dir.mktmpdir("radiant-gem") do |build_dir|
      included = %w[
        config/boot.rb config/environment.rb config/database.sqlite.yml
        db/migrate/001_create_radiant_tables.rb db/schema.rb public/.htaccess
        app/models/page.rb lib/radiant.rb README.md
      ]
      excluded = %w[
        config/database.yml config/master.key config/local.yml config/initializers/local.rb
        db/development.sqlite3 db/private/archive.db public/assets/compiled.css
        public/stylesheets/admin/generated.css public/tmp/local.html
        storage/development.sqlite3 bin/radiant
      ]

      FileUtils.cp(File.join(source, "radiant.gemspec"), build_dir)
      included.each do |file|
        destination = File.join(build_dir, file)
        FileUtils.mkdir_p(File.dirname(destination))
        FileUtils.cp(File.join(source, file), destination)
      end
      excluded.each do |file|
        destination = File.join(build_dir, file)
        FileUtils.mkdir_p(File.dirname(destination))
        FileUtils.touch(destination)
      end
      File.symlink("README.md", File.join(build_dir, "CLAUDE.md"))
      File.symlink(".htaccess", File.join(build_dir, "public/unrelated.html"))

      specification = Gem::Specification.load(File.join(build_dir, "radiant.gemspec"))
      assert_equal included.sort, specification.files.sort
    end
  end
end
