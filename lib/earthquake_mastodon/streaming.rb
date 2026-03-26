require 'json'
require 'net/http'
require 'uri'

module EarthquakeMastodon
  class Streaming
    def initialize(streaming_url)
      @streaming_url = streaming_url
      @callbacks = {}
      @buffer = +''
      @current_event = nil
      @data_lines = []
    end

    def on(event, &block)
      @callbacks[event.to_s] = block
    end

    def connect
      uri = URI(@streaming_url)
      
      Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == 'https') do |http|
        request = Net::HTTP::Get.new(uri)
        request['Accept'] = 'text/event-stream'
        request['Cache-Control'] = 'no-cache'
        
        http.request(request) do |response|
          if response.code == '200'
            response.read_body do |chunk|
              process_chunk(chunk)
            end
          else
            body = ''
            begin
              body = response.body.to_s
            rescue StandardError
              body = ''
            end
            raise ConnectionError, "Failed to connect to streaming: #{response.code} #{body}".strip
          end
        end
      end
    rescue Interrupt
      puts "\nStreaming disconnected"
    end

    private

    def process_chunk(chunk)
      @buffer << chunk

      while (line_end = @buffer.index("\n"))
        line = @buffer.slice!(0..line_end)
        line = line.delete_suffix("\n").delete_suffix("\r")

        if line.empty?
          dispatch_event
          next
        end

        if line.start_with?(':')
          # keep-alive
          next
        elsif line.start_with?('event:')
          @current_event = line.sub(/^event:\s*/, '').strip
        elsif line.start_with?('data:')
          @data_lines << line.sub(/^data:\s*/, '')
        end
      end
    end

    def dispatch_event
      return if @data_lines.empty?

      event = @current_event || 'message'
      raw_data = @data_lines.join("\n")

      payload = parse_payload(raw_data)

      callback = @callbacks[event]
      callback.call(payload) if callback

      any_callback = @callbacks['*']
      any_callback.call(event, payload) if any_callback
    ensure
      @current_event = nil
      @data_lines = []
    end

    def parse_payload(raw_data)
      data = JSON.parse(raw_data)

      # 実装差分対応: { payload: "{...json...}" } 形式
      if data.is_a?(Hash) && data['payload'].is_a?(String)
        begin
          return JSON.parse(data['payload'])
        rescue JSON::ParserError
          return data
        end
      end

      data
    rescue JSON::ParserError
      raw_data
    end
  end

  class ConnectionError < StandardError; end
end
