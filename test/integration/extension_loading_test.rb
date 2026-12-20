require "test_helper"
require "open3"
require "tmpdir"

# Boots Radiant in a separate process with a real extension gem loaded
# (test/support/sample_extension), as a site with that gem in its Gemfile
# would, and checks Rails loads it as an engine.
class ExtensionLoadingTest < ActiveSupport::TestCase
  SAMPLE = Rails.root.join("test/support/sample_extension").to_s

  CHECKS = <<~RUBY
    require File.expand_path("config/environment", ARGV[0])
    engines = Rails.application.railties.select { _1.is_a?(Rails::Engine) }.map { _1.class.name }
    admin = Radiant::AdminUI.instance
    response = Rack::MockRequest.new(Rails.application).get("/sample-extension-check")
    puts JSON.generate(
      engines: engines,
      extensions: Radiant::Extension.extensions.map(&:name),
      model: (SampleExtension::Widget.loaded? rescue false),
      nav: admin.nav["Content"]&.[]("Samples")&.url,
      route: response.body
    )
  RUBY

  # One boot for all the tests. Radiant's lib goes on the load path, as
  # it is when Radiant is a gem.
  def self.boot
    @boot ||= Dir.mktmpdir do |dir|
      env = { "RAILS_ENV" => "test", "DATABASE_URL" => "sqlite3:#{dir}/boot.sqlite3" }
      Open3.capture3(env, RbConfig.ruby, "-I", Rails.root.join("lib").to_s, "-I", "#{SAMPLE}/lib",
                     "-rsample_extension", "-e", CHECKS, Rails.root.to_s)
    end
  end

  setup do
    out, err, status = self.class.boot
    assert status.success?, err
    @result = JSON.parse(out.lines.last)
  end

  test "loads the extension as a Rails engine" do
    assert_includes @result["engines"], "SampleExtension::Engine"
  end

  test "doesn't load Radiant::Extension itself as an engine" do
    refute_includes @result["engines"], "Radiant::Extension"
  end

  test "lists the extension" do
    assert_equal ["SampleExtension::Engine"], @result["extensions"]
  end

  test "autoloads the extension's models" do
    assert @result["model"]
  end

  test "adds the extension's admin navigation" do
    assert_equal "/admin/samples", @result["nav"]
  end

  test "draws the extension's routes" do
    assert_equal "sample extension route", @result["route"]
  end
end
