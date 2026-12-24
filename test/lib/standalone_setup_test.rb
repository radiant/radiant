require "test_helper"
require "open3"
require "tmpdir"

class StandaloneSetupTest < ActiveSupport::TestCase
  test "generates a standalone app and leaves an existing destination alone" do
    Dir.mktmpdir do |directory|
      site = File.join(directory, "site")
      command = [RbConfig.ruby, Rails.root.join("bin/radiant").to_s, "new", site]

      output, status = Open3.capture2e(*command)
      assert status.success?, output

      %w[Gemfile bin/rails config/database.yml db/schema.rb db/seeds.rb].each do |file|
        assert File.file?(File.join(site, file)), "#{file} is missing"
      end
      assert File.executable?(File.join(site, "bin/rails"))

      database_config = File.join(site, "config/database.yml")
      File.write(database_config, "site-specific settings")
      output, status = Open3.capture2e(*command)
      refute status.success?
      assert_includes output, "Destination already exists"
      assert_equal "site-specific settings", File.read(database_config)
    end
  end
end
