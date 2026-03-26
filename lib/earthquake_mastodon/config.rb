require 'fileutils'
require 'json'
require 'uri'

module EarthquakeMastodon
  class Config
    CONFIG_DIR = File.expand_path('~/.earthquake-mastodon')
    CREDENTIALS_FILE = File.join(CONFIG_DIR, 'credentials.json')
    CONFIG_FILE = File.join(CONFIG_DIR, 'config.json')

    def self.setup
      FileUtils.mkdir_p(CONFIG_DIR) unless File.exist?(CONFIG_DIR)
    end

    def self.save_credentials(instance_url, access_token, name = nil)
      setup
      credentials = load_all_credentials
      
      # URLを正規化
      url = instance_url
      url = "https://#{url}" unless url.start_with?('http://', 'https://')
      url = url.chomp('/')
      
      # 別名がなければホスト名を使用
      key = name || URI.parse(url).host || url
      
      credentials[key] = {
        instance_url: url,
        access_token: access_token
      }
      
      File.write(CREDENTIALS_FILE, JSON.pretty_generate(credentials))
      puts "Credentials saved for: #{key}"
    end

    def self.load_credentials(key_or_url = nil)
      setup
      credentials = load_all_credentials
      
      return nil if credentials.empty?
      
      if key_or_url.nil?
        # 最初のエントリを返す
        instance_data = credentials.values.first
      else
        # URLまたはキーで検索
        instance_data = credentials[key_or_url]
        
        if instance_data.nil?
          # URLのホスト名で検索
          credentials.each do |key, data|
            if data['instance_url'].include?(key_or_url) || key.include?(key_or_url)
              instance_data = data
              break
            end
          end
        end
      end
      
      instance_data
    end

    def self.load_all_credentials
      setup
      return {} unless File.exist?(CREDENTIALS_FILE)
      JSON.parse(File.read(CREDENTIALS_FILE))
    rescue JSON::ParserError
      {}
    end

    def self.list_credentials
      credentials = load_all_credentials
      credentials.map { |key, data| { key: key, instance_url: data['instance_url'] } }
    end

    def self.delete_credentials(key)
      credentials = load_all_credentials
      if credentials.delete(key)
        File.write(CREDENTIALS_FILE, JSON.pretty_generate(credentials))
        true
      else
        false
      end
    end

    def self.config_exists?
      File.exist?(CREDENTIALS_FILE)
    end

    def self.config_file
      setup
      CONFIG_FILE
    end

    def self.save_preferences(preferences = {})
      setup
      File.write(CONFIG_FILE, JSON.pretty_generate(preferences))
    end

    def self.load_preferences
      setup
      return {} unless File.exist?(CONFIG_FILE)
      JSON.parse(File.read(CONFIG_FILE))
    rescue JSON::ParserError
      {}
    end
  end
end
