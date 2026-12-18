# A minimal extension gem, laid out as the generator makes one, for
# test/integration/extension_loading_test.rb. Loaded before Radiant boots,
# as Bundler loads an extension gem.
require "rails"
require "radiant/extension"

module SampleExtension
  class Engine < Rails::Engine
    include Radiant::Extension
    isolate_namespace SampleExtension

    extension_name "Sample"
    version        "0.1.0"

    nav "Content" do |tab|
      tab.add_item "Samples", "/admin/samples"
    end
  end
end
