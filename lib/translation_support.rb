class TranslationSupport
  class << self
    
    #Retrieve US word set
    def get_translation_keys(language_root, suffix=nil)
      (dummy_comments, words) = read_file("#{language_root}/en#{suffix}.yml", 'en')
      words
    end
    
    #Retrieve comments, translation data in hash form
    def read_file(filename, basename)
      (comments, data) = IO.read(filename).split(/\n#{basename}:\s*\n/)   #Add error checking for failed file read?
      return comments, create_hash(data, basename)
    end
    
    #Creates hash of translation data
    def create_hash(data, basename)
      words = Hash.new
      return words if !data
      parent = Array.new
      previous_key = 'base'
      data.split("\n").each do |w|
        next if w.strip.blank?
        (key, value) = w.split(':', 2)
        value ||= ''
        shift = (key =~ /\w/)/2 - parent.size                             #Determine level of current key in comparison to parent array
        key = key.sub(/^\s+/,'')
        parent << previous_key if shift > 0                               #If key is child of previous key, add previous key as parent
        (shift * -1).times { parent.pop } if shift < 0                      #If key is not related to previous key, remove parent keys
        previous_key = key                                                #Track key in case next key is child of this key
        words[parent.join(':') + ':' + key] = value unless key.blank?
      end
      words
    end
    
    def open_available_tags(filename)
      data = YAML::load(File.open("#{filename}"))
      data.to_s
    end
    
    # Brings a language pack's file into line with the English one, as
    # radiant:i18n:sync does: a key English has and the pack doesn't is
    # added with its English text, a key English no longer has is
    # removed, and every other translation is kept. Keys are written in
    # alphabetical order, each level sorted, under the comments that come
    # before the file's language key. Unlike read_file and write_file it
    # reads and writes the files as YAML, so lists (such as the date
    # order) and quoted text are kept as they are.
    def sync(english_file, filename)
      language = File.basename(filename, ".yml")
      words = flatten(YAML.load_file(english_file, permitted_classes: [Symbol])["en"] || {})
      text = File.read(filename, encoding: "UTF-8")
      comments = text[/\A(.*?)^#{Regexp.escape(language)}:[ \t]*$/m, 1] || ""
      other = flatten((YAML.safe_load(text, permitted_classes: [Symbol]) || {})[language] || {})
      words.each { |key, value| other[key] = value if other[key].nil? }
      other.select! { |key, _| words.key?(key) }
      yaml = YAML.dump(language => nest(other.sort.to_h)).delete_prefix("---\n")
      File.write(filename, comments + yaml)
    end

    # { "a" => { "b" => 1 } } as { ["a", "b"] => 1 }; a list is a value.
    def flatten(hash, path = [])
      hash.each_with_object({}) do |(key, value), flat|
        if value.is_a?(Hash)
          flat.merge!(flatten(value, path + [key.to_s]))
        else
          flat[path + [key.to_s]] = value
        end
      end
    end

    def nest(flat)
      flat.each_with_object({}) do |(path, value), hash|
        *parents, last = path
        parents.inject(hash) { |level, key| level[key] ||= {} }[last] = value
      end
    end

    #Writes to file from translation data hash structure
    def write_file(filename,basename,comments,words)
      File.open(filename, "w") do |log|
        log.puts(comments+"\n"+basename+": \n")
        words.sort.each do |k,v|
          keys = k.split(':')
          (keys.size-1).times { keys[keys.size-1] = '  ' + keys[keys.size-1] }   #Add indentation for children keys
          log.puts(keys[keys.size-1]+':'+v+"\n")
        end
      end
    end
    
  end
end