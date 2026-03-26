require 'json'
require 'httparty'
require 'uri'

module EarthquakeMastodon
  class API
    include HTTParty
    attr_reader :instance_url

    def initialize(instance_url, access_token)
      @instance_url = normalize_url(instance_url)
      @access_token = access_token
      self.class.base_uri(@instance_url)
      @headers = {
        'Authorization' => "Bearer #{@access_token}",
        'Content-Type' => 'application/json'
      }
    end

    # タイムラインを取得（タイプ指定）
    def timeline(type = 'home', limit = 20)
      case type.to_s.downcase
      when 'home'
        home_timeline(limit)
      when 'local'
        local_timeline(limit)
      when 'public'
        public_timeline(limit)
      else
        raise ArgumentError, "Unknown timeline type: #{type}"
      end
    end

    # ホームタイムラインを取得
    def home_timeline(limit = 20)
      response = self.class.get('/api/v1/timelines/home', 
        headers: @headers,
        query: { limit: limit }
      )
      parse_response(response)
    end

    # ローカルタイムラインを取得
    def local_timeline(limit = 20)
      response = self.class.get('/api/v1/timelines/public',
        headers: @headers,
        query: { limit: limit, local: true }
      )
      parse_response(response)
    end

    # グローバル/公開タイムラインを取得
    def public_timeline(limit = 20)
      response = self.class.get('/api/v1/timelines/public',
        headers: @headers,
        query: { limit: limit, local: false }
      )
      parse_response(response)
    end

    # トゥートを作成
    def create_status(text, in_reply_to_id: nil, media_ids: [], sensitive: false, spoiler_text: nil, visibility: 'public')
      params = {
        status: text,
        sensitive: sensitive
      }
      params[:in_reply_to_id] = in_reply_to_id if in_reply_to_id
      params[:media_ids] = media_ids if media_ids.any?
      params[:spoiler_text] = spoiler_text if spoiler_text
      params[:visibility] = visibility if visibility

      response = self.class.post('/api/v1/statuses',
        headers: @headers,
        body: params.to_json
      )
      parse_response(response)
    end

    # トゥートを削除
    def delete_status(status_id)
      response = self.class.delete("/api/v1/statuses/#{status_id}",
        headers: @headers
      )
      parse_response(response)
    end

    # トゥートをお気に入りに追加
    def favorite(status_id)
      response = self.class.post("/api/v1/statuses/#{status_id}/favourite",
        headers: @headers
      )
      parse_response(response)
    end

    # トゥートをお気に入りから削除
    def unfavorite(status_id)
      response = self.class.post("/api/v1/statuses/#{status_id}/unfavourite",
        headers: @headers
      )
      parse_response(response)
    end

    # トゥートをブースト
    def reblog(status_id)
      response = self.class.post("/api/v1/statuses/#{status_id}/reblog",
        headers: @headers
      )
      parse_response(response)
    end

    # ブーストを解除
    def unreblog(status_id)
      response = self.class.post("/api/v1/statuses/#{status_id}/unreblog",
        headers: @headers
      )
      parse_response(response)
    end

    # 認証したユーザーの情報を取得
    def verify_credentials
      response = self.class.get('/api/v1/accounts/verify_credentials',
        headers: @headers
      )
      parse_response(response)
    end

    # 投稿を取得
    def get_status(status_id)
      response = self.class.get("/api/v1/statuses/#{status_id}",
        headers: @headers
      )
      parse_response(response)
    end

    # 通知一覧を取得
    def notifications(limit = 20)
      response = self.class.get('/api/v1/notifications',
        headers: @headers,
        query: { limit: limit }
      )
      parse_response(response)
    end

    # アカウントIDからプロフィールを取得
    def get_account(account_id)
      response = self.class.get("/api/v1/accounts/#{account_id}",
        headers: @headers
      )
      parse_response(response)
    end

    # acct(@name@domain)からプロフィールを取得
    def lookup_account(acct)
      response = self.class.get('/api/v1/accounts/lookup',
        headers: @headers,
        query: { acct: acct.to_s.sub(/^@/, '') }
      )
      parse_response(response)
    end

    # ユーザーの投稿一覧を取得
    def account_statuses(account_id, limit = 20)
      response = self.class.get("/api/v1/accounts/#{account_id}/statuses",
        headers: @headers,
        query: {
          limit: limit,
          exclude_replies: false,
          exclude_reblogs: false
        }
      )
      parse_response(response)
    end

    # ストリーミングエンドポイント（Server-Sent Events）
    def streaming_url(stream_type = 'home')
      case stream_type.to_s.downcase
      when 'home'
        "#{@instance_url}/api/v1/streaming/user?access_token=#{@access_token}"
      when 'local'
        "#{@instance_url}/api/v1/streaming/public/local?access_token=#{@access_token}"
      when 'public'
        "#{@instance_url}/api/v1/streaming/public?access_token=#{@access_token}"
      else
        "#{@instance_url}/api/v1/streaming/#{stream_type}?access_token=#{@access_token}"
      end
    end

    private

    def normalize_url(url)
      raise ArgumentError, 'Instance URL is missing' if url.nil? || url.to_s.strip.empty?

      url = "https://#{url}" unless url.start_with?('http://', 'https://')
      url = url.chomp('/') if url.end_with?('/')
      url
    end

    def parse_response(response)
      if response.code == 200 || response.code == 201
        JSON.parse(response.body)
      elsif response.code == 401
        raise AuthenticationError, 'Invalid access token'
      elsif response.code == 404
        raise NotFoundError, 'Resource not found'
      else
        raise APIError, "API Error: #{response.code} - #{response.body}"
      end
    end
  end

  class AuthenticationError < StandardError; end
  class NotFoundError < StandardError; end
  class APIError < StandardError; end
end
