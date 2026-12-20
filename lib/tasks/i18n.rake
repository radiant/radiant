# Radiant 1's radiant:i18n:sync (lib/tasks/translate.rake), for language
# packs: each pack's files on the translation path (a path with
# "language_pack" in it) are brought into line with Radiant's English, as
# TranslationSupport.sync describes. Radiant's English itself is left
# alone. Run it where the packs are installed, such as a checkout of a
# pack with Bundler's local override (bundle config set --local
# local.<gem> <path>), since it writes to the packs' files.
namespace :radiant do
  namespace :i18n do
    desc "Syncs all available translations to the English master"
    task sync: :environment do
      require "translation_support"
      english = Rails.root.join("config/locales/en.yml").to_s
      I18n.load_path.map(&:to_s).uniq.sort.each do |filename|
        next unless filename.match?("language_pack") && filename.end_with?(".yml")
        next if filename.match?("_available_tags")
        puts "Syncing #{File.basename(filename, '.yml')}"
        TranslationSupport.sync(english, filename)
      end
    end
  end
end
