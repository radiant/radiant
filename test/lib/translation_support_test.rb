require "test_helper"
require "translation_support"
require "rake"

class TranslationSupportTest < ActiveSupport::TestCase
  test "TranslationSupport is defined" do
    assert defined?(TranslationSupport)
  end

  test "responds to get_translation_keys" do
    assert_respond_to TranslationSupport, :get_translation_keys
  end

  test "responds to read_file" do
    assert_respond_to TranslationSupport, :read_file
  end

  test "responds to create_hash" do
    assert_respond_to TranslationSupport, :create_hash
  end

  test "create_hash returns empty hash for nil data" do
    result = TranslationSupport.create_hash(nil, "en")
    assert_equal({}, result)
  end

  test "create_hash parses simple yaml-like structure" do
    data = "  key: value"
    result = TranslationSupport.create_hash(data, "en")
    assert_kind_of Hash, result
    refute_empty result
  end

  test "responds to write_file" do
    assert_respond_to TranslationSupport, :write_file
  end
end

# TranslationSupport.sync and the radiant:i18n:sync task that uses it.
class TranslationSupportSyncTest < ActiveSupport::TestCase
  setup do
    @dir = Dir.mktmpdir("i18n_sync")
    @english = File.join(@dir, "en.yml")
    File.write(@english, <<~YAML)
      ---
      en:
        save: "Save"
        page:
          title: 'Title'
          status: "Status: %{name}"
        date:
          order:
            - :day
            - :month
            - :year
    YAML
  end

  teardown { FileUtils.remove_entry(@dir) }

  def pack(text, name = "nl.yml")
    File.join(@dir, name).tap { |file| File.write(file, text) }
  end

  test "keeps translations, adds what English has, and drops what it doesn't" do
    file = pack(<<~YAML)
      # Dutch, by its translators
      ---
      nl:
        page:
          title: "Titel"
        removed: "Weg"
    YAML
    TranslationSupport.sync(@english, file)
    text = File.read(file)
    assert text.start_with?("# Dutch, by its translators\n---\nnl:\n"), text
    assert_equal({ "date" => { "order" => %i[day month year] },
                   "page" => { "status" => "Status: %{name}", "title" => "Titel" },
                   "save" => "Save" },
                 YAML.safe_load(text, permitted_classes: [Symbol])["nl"])
    assert_operator text.index("date:"), :<, text.index("page:"), "alphabetical"
    assert_operator text.index("status:"), :<, text.index("title:"), "each level sorted"
  end

  test "a key with no translation is given the English" do
    file = pack("nl:\n  save:\n  page:\n    title: Titel\n")
    TranslationSupport.sync(@english, file)
    assert_equal "Save", YAML.load_file(file, permitted_classes: [Symbol])["nl"]["save"]
  end

  test "syncing again changes nothing" do
    file = pack("nl:\n  save: Opslaan\n")
    TranslationSupport.sync(@english, file)
    once = File.read(file)
    TranslationSupport.sync(@english, file)
    assert_equal once, File.read(file)
  end

  test "Radiant's own English, lists and all, syncs whole" do
    english = Rails.root.join("config/locales/en.yml").to_s
    file = pack(File.read(english).sub(/^en:/, "xx:"), "xx.yml")
    TranslationSupport.sync(english, file)
    assert_equal YAML.load_file(english, permitted_classes: [Symbol])["en"],
                 YAML.load_file(file, permitted_classes: [Symbol])["xx"]
  end

  test "the task syncs each language pack's files, not other translations or tag help" do
    packs = File.join(@dir, "radiant-dutch_language_pack-extension/config/locales")
    FileUtils.mkdir_p(packs)
    dutch = File.join(packs, "nl.yml").tap { File.write(_1, "nl:\n  account: Account (nl)\n  gone: Weg\n") }
    tags = File.join(packs, "nl_available_tags.yml").tap { File.write(_1, "nl:\n  desc: {}\n") }
    other = pack("fr:\n  gone: Parti\n", "fr.yml")
    Rails.application.load_tasks unless Rake::Task.task_defined?("radiant:i18n:sync")
    saved = I18n.load_path.dup
    I18n.load_path += [dutch, tags, other]
    out, = capture_io { Rake::Task["radiant:i18n:sync"].execute }
    assert_equal "Syncing nl\n", out
    synced = YAML.load_file(dutch, permitted_classes: [Symbol])["nl"]
    assert_equal "Account (nl)", synced["account"]
    assert_nil synced["gone"]
    assert_equal "English", synced["this_file_language"], "English added"
    assert_equal "nl:\n  desc: {}\n", File.read(tags)
    assert_equal "fr:\n  gone: Parti\n", File.read(other)
  ensure
    I18n.load_path = saved if saved
  end
end
