require 'spec_helper'

RSpec.describe EarthquakeMastodon::Config do
  let(:config_dir) { File.expand_path('~/.earthquake-mastodon-test') }
  
  before do
    stub_const('EarthquakeMastodon::Config::CONFIG_DIR', config_dir)
    stub_const('EarthquakeMastodon::Config::CREDENTIALS_FILE', File.join(config_dir, 'credentials.json'))
    FileUtils.mkdir_p(config_dir)
  end
  
  after do
    FileUtils.rm_rf(config_dir) if File.exist?(config_dir)
  end

  describe '.save_credentials' do
    it 'saves credentials to file' do
      EarthquakeMastodon::Config.save_credentials('mastodon.social', 'test-token-123')
      
      credentials = EarthquakeMastodon::Config.load_all_credentials
      expect(credentials).to have_key('mastodon.social')
      expect(credentials['mastodon.social']['access_token']).to eq('test-token-123')
    end
  end

  describe '.load_credentials' do
    it 'returns nil when no credentials exist' do
      expect(EarthquakeMastodon::Config.load_credentials).to be_nil
    end

    it 'loads saved credentials' do
      EarthquakeMastodon::Config.save_credentials('mastodon.social', 'test-token-123')
      
      credentials = EarthquakeMastodon::Config.load_credentials('mastodon.social')
      expect(credentials['access_token']).to eq('test-token-123')
    end
  end

  describe '.list_credentials' do
    it 'lists all saved credentials' do
      EarthquakeMastodon::Config.save_credentials('mastodon.social', 'token1')
      EarthquakeMastodon::Config.save_credentials('fosstodon.org', 'token2')
      
      list = EarthquakeMastodon::Config.list_credentials
      expect(list.length).to eq(2)
    end
  end
end
