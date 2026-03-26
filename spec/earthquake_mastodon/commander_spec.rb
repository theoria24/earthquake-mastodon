require 'spec_helper'

RSpec.describe EarthquakeMastodon::Commander do
  let(:api) { instance_double(EarthquakeMastodon::API) }
  let(:commander) { described_class.new(api, current_user_id: 'u1', current_user_acct: 'alice') }

  before do
    allow(EarthquakeMastodon::UI).to receive(:display_help)
    allow(EarthquakeMastodon::UI).to receive(:display_error)
    allow(EarthquakeMastodon::UI).to receive(:display_info)
    allow(EarthquakeMastodon::UI).to receive(:display_success)
    allow(EarthquakeMastodon::UI).to receive(:display_status)
    allow(EarthquakeMastodon::UI).to receive(:display_timeline)
    allow(EarthquakeMastodon::UI).to receive(:display_notification)
    allow(EarthquakeMastodon::UI).to receive(:display_profile)
  end

  describe 'toot commands' do
    it 'posts with default visibility via :toot' do
      expect(api).to receive(:create_status).with('hello world', visibility: 'public').and_return({ 'id' => '1' })

      commander.send(:handle_command, ':toot hello world')
    end

    it 'posts with explicit visibility via :toot_as' do
      expect(api).to receive(:create_status).with('secret', visibility: 'private').and_return({ 'id' => '2' })

      commander.send(:handle_command, ':toot_as private secret')
    end

    it 'shows error for invalid visibility via :toot_as' do
      expect(api).not_to receive(:create_status)

      commander.send(:handle_command, ':toot_as friends-only hello')

      expect(EarthquakeMastodon::UI).to have_received(:display_error).with(/Invalid visibility/)
    end
  end

  describe ':reply' do
    it 'inherits visibility from replied status cache' do
      commander.send(:register_internal_id, { 'id' => '100', 'visibility' => 'private' })

      expect(api).to receive(:create_status).with(
        'reply text',
        in_reply_to_id: '100',
        visibility: 'private'
      ).and_return({ 'id' => '200' })

      commander.send(:handle_command, ':reply $1 reply text')
    end
  end
end
