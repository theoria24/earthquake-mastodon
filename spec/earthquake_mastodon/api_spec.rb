require 'spec_helper'

RSpec.describe EarthquakeMastodon::API do
  def fake_response(code:, body:)
    Struct.new(:code, :body).new(code, body)
  end

  describe '#timeline' do
    it 'dispatches to home_timeline for home' do
      api = described_class.new('mastodon.social', 'token')
      expect(api).to receive(:home_timeline).with(5).and_return([])

      expect(api.timeline('home', 5)).to eq([])
    end

    it 'raises for unknown timeline type' do
      api = described_class.new('mastodon.social', 'token')

      expect { api.timeline('unknown', 5) }
        .to raise_error(ArgumentError, /Unknown timeline type/)
    end
  end

  describe '#create_status' do
    it 'posts status with visibility and optional params' do
      api = described_class.new('mastodon.social', 'token')
      response = fake_response(code: 201, body: '{"id":"123"}')

      expect(described_class).to receive(:post) do |path, options|
        expect(path).to eq('/api/v1/statuses')
        expect(options[:headers]['Authorization']).to eq('Bearer token')

        payload = JSON.parse(options[:body])
        expect(payload['status']).to eq('hello')
        expect(payload['visibility']).to eq('private')
        expect(payload['in_reply_to_id']).to eq('99')

        response
      end

      result = api.create_status('hello', in_reply_to_id: '99', visibility: 'private')
      expect(result['id']).to eq('123')
    end
  end

  describe '#verify_credentials' do
    it 'raises AuthenticationError when token is invalid' do
      api = described_class.new('mastodon.social', 'bad-token')
      response = fake_response(code: 401, body: '{"error":"The access token is invalid"}')

      allow(described_class).to receive(:get).and_return(response)

      expect { api.verify_credentials }
        .to raise_error(EarthquakeMastodon::AuthenticationError, 'Invalid access token')
    end
  end

  describe '#streaming_url' do
    it 'returns known stream endpoints' do
      api = described_class.new('https://mastodon.social', 'token')

      expect(api.streaming_url('home')).to eq('https://mastodon.social/api/v1/streaming/user?access_token=token')
      expect(api.streaming_url('local')).to eq('https://mastodon.social/api/v1/streaming/public/local?access_token=token')
      expect(api.streaming_url('public')).to eq('https://mastodon.social/api/v1/streaming/public?access_token=token')
    end
  end
end
