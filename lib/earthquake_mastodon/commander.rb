begin
  require 'readline'
rescue LoadError
  require 'reline'
  Readline = Reline unless defined?(Readline)
end
require 'set'

module EarthquakeMastodon
  class Commander
    INTERNAL_ID_MAX = 1000
    VALID_VISIBILITIES = %w[public unlisted private direct].freeze
    VALID_CW_MODES = %w[open close].freeze

    def initialize(api, current_user_id: nil, current_user_acct: nil)
      @api = api
      @running = true
      @timeline_cache = []
      @internal_to_status_id = {}
      @status_id_to_internal = {}
      @status_id_to_status = {}
      @internal_id_order = []
      @next_internal_id = 1
      @id_map_mutex = Mutex.new
      @output_mutex = Mutex.new
      @streaming_thread = nil
      @current_timeline_type = 'home'
      @current_stream_type = 'home'
      @current_user_id = current_user_id&.to_s
      @current_user_acct = current_user_acct&.to_s
      @toggled_cw_status_ids = Set.new
      
      # Load preferences from config file
      prefs = EarthquakeMastodon::Config.load_preferences
      @default_visibility = prefs['default_visibility'] || 'public'
      @default_cw_open = prefs['default_cw_open'] || false
    end

    def run
      print_prompt
      
      while @running
        line = Readline.readline('⚡ ', true)
        next if line.nil? || line.empty?
        
        process_command(line)
        print_prompt
      end
    rescue Interrupt
      puts "\nExit"
    end

    private

    def process_command(input)
      if input.start_with?(':')
        handle_command(input)
      else
        # 通常のテキストはトゥートとして投稿
        handle_toot(input)
      end
    end

    def handle_command(input)
      parts = input.split(nil, 2)
      command = parts[0][1..-1].downcase # ':' を削除
      args = parts[1]

      case command
      when 'help'
        UI.display_help
      when 'toot'
        handle_toot(args || '')
      when 'toot_cw'
        handle_toot_cw(args)
      when 'toot_as'
        handle_toot_as(args)
      when 'vis', 'visibility'
        handle_visibility(args)
      when 'recent'
        handle_recent(args)
      when 'favorite'
        handle_favorite(args)
      when 'unfavorite'
        handle_unfavorite(args)
      when 'boost'
        handle_boost(args)
      when 'unboost'
        handle_unboost(args)
      when 'delete'
        handle_delete(args)
      when 'reply'
        handle_reply(args)
      when 'attachments'
        handle_attachments(args)
      when 'attachments_open'
        handle_attachments_open(args)
      when 'show'
        handle_show(args)
      when 'profile'
        handle_profile(args)
      when 'notifications'
        handle_notifications(args)
      when 'cw'
        handle_cw(args)
      when 'cw_mode'
        handle_cw_mode(args)
      when 'instance'
        handle_instance(args)
      when 'stream'
        handle_stream(args)
      when 'exit'
        stop_streaming
        @running = false
      else
        UI.display_error("Unknown command: :#{command}")
      end
    rescue StandardError => e
      UI.display_error(e.message)
    end

    def handle_toot(text, visibility: @default_visibility)
      if text.nil? || text.empty?
        UI.display_error("Please provide text to toot")
        return
      end

      status = @api.create_status(text, visibility: visibility)
      UI.display_success("Toot posted: #{status['id']} (#{visibility})")
    end

    def handle_toot_cw(args)
      if args.nil? || args.strip.empty?
        UI.display_error('Usage: :toot_cw <cw text> | <text>')
        return
      end

      cw_text, text = args.split('|', 2).map { |v| v&.strip }
      if cw_text.nil? || cw_text.empty? || text.nil? || text.empty?
        UI.display_error('Usage: :toot_cw <cw text> | <text>')
        return
      end

      status = @api.create_status(text, visibility: @default_visibility, spoiler_text: cw_text)
      UI.display_success("CW toot posted: #{status['id']} (#{@default_visibility})")
    end

    def handle_toot_as(args)
      if args.nil? || args.strip.empty?
        UI.display_error("Usage: :toot_as <public|unlisted|private|direct> <text>")
        return
      end

      visibility, text = args.split(nil, 2)
      visibility = visibility.to_s.downcase

      unless VALID_VISIBILITIES.include?(visibility)
        UI.display_error("Invalid visibility: #{visibility}")
        UI.display_info("Available: #{VALID_VISIBILITIES.join(', ')}")
        return
      end

      if text.nil? || text.strip.empty?
        UI.display_error("Please provide text to toot")
        return
      end

      handle_toot(text, visibility: visibility)
    end

    def handle_visibility(args)
      vis = args.to_s.strip.downcase

      if vis.empty?
        UI.display_info("Default visibility: #{@default_visibility}")
        UI.display_info("Available: #{VALID_VISIBILITIES.join(', ')}")
        return
      end

      unless VALID_VISIBILITIES.include?(vis)
        UI.display_error("Invalid visibility: #{vis}")
        UI.display_info("Available: #{VALID_VISIBILITIES.join(', ')}")
        return
      end

      @default_visibility = vis
      save_preferences
      UI.display_success("Default visibility set to: #{@default_visibility}")
    end

    def handle_recent(args = nil)
      tokens = args.to_s.strip.split
      limit = 10

      if tokens.last&.match?(/^\d+$/)
        limit = tokens.pop.to_i
        limit = 1 if limit < 1
        limit = 40 if limit > 40
      end

      first = tokens.first

      if first&.start_with?('@')
        acct = first
        UI.display_info("Loading recent posts for #{acct}...")
        account = @api.lookup_account(acct)
        statuses = @api.account_statuses(account['id'], limit).reverse
      else
        timeline_type = first.to_s.downcase
        timeline_type = 'home' if timeline_type.empty?

        unless %w[home local public].include?(timeline_type)
          UI.display_error("Unknown timeline type: #{timeline_type}")
          UI.display_info("Usage: :recent [home|local|public|@acct] [limit]")
          return
        end

        UI.display_info("Loading #{timeline_type} timeline...")
        statuses = @api.timeline(timeline_type, limit).reverse
        @current_timeline_type = timeline_type
      end

      @timeline_cache = statuses
      UI.display_timeline(
        statuses,
        current_user_id: @current_user_id,
        current_user_acct: @current_user_acct,
        cw_open_resolver: method(:cw_open_for_status?)
      ) do |status|
        register_internal_id(status)
      end
    end

    def handle_favorite(id_str)
      id = extract_id(id_str)
      @api.favorite(id)
      UI.display_success("Toot favorited: #{id}")
    end

    def handle_unfavorite(id_str)
      id = extract_id(id_str)
      @api.unfavorite(id)
      UI.display_success("Toot unfavorited: #{id}")
    end

    def handle_boost(id_str)
      id = extract_id(id_str)
      @api.reblog(id)
      UI.display_success("Toot boosted: #{id}")
    end

    def handle_unboost(id_str)
      id = extract_id(id_str)
      @api.unreblog(id)
      UI.display_success("Boost removed: #{id}")
    end

    def handle_delete(id_str)
      id = extract_id(id_str)
      @api.delete_status(id)
      UI.display_success("Toot deleted: #{id}")
    end

    def handle_reply(args)
      if args.nil? || args.strip.empty?
        UI.display_error("Usage: :reply <id|$n> <text>")
        return
      end

      id_str, text = args.split(nil, 2)

      unless id_str && text && !text.strip.empty?
        UI.display_error("Usage: :reply <id|$n> <text>")
        return
      end

      reply_to_id = extract_id(id_str)
      inherited_visibility = reply_visibility(reply_to_id)
      status = @api.create_status(text, in_reply_to_id: reply_to_id, visibility: inherited_visibility)
      UI.display_success("Reply posted: #{status['id']} (replying to: #{reply_to_id}, #{inherited_visibility})")
    end

    def handle_attachments(args)
      if args.nil? || args.strip.empty?
        UI.display_error('Usage: :attachments <id|$n>')
        return
      end

      status_id = extract_id(args).to_s
      status = @id_map_mutex.synchronize { @status_id_to_status[status_id] }
      status ||= @api.get_status(status_id)

      target_status = status['reblog'].is_a?(Hash) ? status['reblog'] : status
      media = target_status['media_attachments'] || []

      if media.empty?
        UI.display_info('No attachments in this post')
        return
      end

      UI.display_info("Attachments for status #{target_status['id']}:")
      media.each_with_index do |item, index|
        type = item['type'] || 'unknown'
        url = item['url'] || item['remote_url'] || item['preview_url'] || '(no url)'
        preview = item['preview_url']

        puts "  [#{index + 1}] #{type}: #{url}"
        puts "      preview: #{preview}" if preview && preview != url
      end
    end

    def handle_attachments_open(args)
      if args.nil? || args.strip.empty?
        UI.display_error('Usage: :attachments_open <id|$n> [index]')
        return
      end

      id_str, index_str = args.split(nil, 2)
      status_id = extract_id(id_str).to_s

      status = @id_map_mutex.synchronize { @status_id_to_status[status_id] }
      status ||= @api.get_status(status_id)

      target_status = status['reblog'].is_a?(Hash) ? status['reblog'] : status
      media = target_status['media_attachments'] || []

      if media.empty?
        UI.display_info('No attachments in this post')
        return
      end

      index = index_str.to_s.strip.empty? ? 1 : index_str.to_i
      if index < 1 || index > media.length
        UI.display_error("Attachment index out of range: #{index} (1-#{media.length})")
        return
      end

      item = media[index - 1]
      url = item['url'] || item['remote_url'] || item['preview_url']
      if url.nil? || url.empty?
        UI.display_error('Attachment URL is missing')
        return
      end

      open_url(url)
      UI.display_success("Opened attachment #{index}: #{url}")
    end

    def handle_show(args)
      if args.nil? || args.strip.empty?
        UI.display_error('Usage: :show <id|$n>')
        return
      end

      status_id = extract_id(args).to_s
      status = @id_map_mutex.synchronize { @status_id_to_status[status_id] }
      status ||= @api.get_status(status_id)

      internal_id = register_internal_id(status)
      UI.display_status(
        status,
        internal_id: internal_id,
        current_user_id: @current_user_id,
        current_user_acct: @current_user_acct,
        cw_open: cw_open_for_status?(status)
      )
    end

    def open_url(url)
      escaped = "'#{url.to_s.gsub("'", %q('\\''))}'"

      case RUBY_PLATFORM
      when /darwin/
        system("open #{escaped}")
      when /linux/
        system("xdg-open #{escaped} >/dev/null 2>&1 &")
      when /mswin|mingw|cygwin/
        system("start #{escaped}")
      else
        raise "Unsupported platform for opening URLs"
      end
    end

    def handle_profile(args)
      arg = args.to_s.strip
      if arg.empty?
        UI.display_error('Usage: :profile <id|$n|@acct>')
        return
      end

      account = if arg.start_with?('@') || arg.include?('@')
                  @api.lookup_account(arg)
                else
                  status_id = extract_id(arg).to_s
                  status = @id_map_mutex.synchronize { @status_id_to_status[status_id] }
                  status ||= @api.get_status(status_id)

                  target_status = status['reblog'].is_a?(Hash) ? status['reblog'] : status
                  target_status['account'] || @api.get_account(target_status['account']['id'])
                end

      UI.display_profile(account)
    end

    def handle_notifications(args)
      limit = args.to_s.strip
      limit = limit.empty? ? 20 : limit.to_i
      limit = 1 if limit < 1
      limit = 40 if limit > 40

      UI.display_info("Loading notifications (#{limit})...")
      items = @api.notifications(limit).reverse

      if items.empty?
        UI.display_info('No notifications')
        return
      end

      items.each do |item|
        status_ref = nil
        if item['status'].is_a?(Hash)
          status_ref = register_internal_id(item['status'])
        end
        UI.display_notification(item, status_ref: status_ref)
      end
    end

    def handle_cw(args)
      if args.nil? || args.strip.empty?
        UI.display_error('Usage: :cw <id|$n>')
        return
      end

      status_id = extract_id(args).to_s
      @id_map_mutex.synchronize do
        if @toggled_cw_status_ids.include?(status_id)
          @toggled_cw_status_ids.delete(status_id)
        else
          @toggled_cw_status_ids.add(status_id)
        end
      end

      opened = cw_open_for_status_id?(status_id)

      status = @id_map_mutex.synchronize { @status_id_to_status[status_id] }
      status ||= @api.get_status(status_id)

      internal_id = @id_map_mutex.synchronize { @status_id_to_internal[status_id] }
      UI.display_status(
        status,
        internal_id: internal_id,
        current_user_id: @current_user_id,
        current_user_acct: @current_user_acct,
        cw_open: opened
      )
      UI.display_info(opened ? 'CW opened' : 'CW closed')
    end

    def handle_cw_mode(args)
      mode = args.to_s.strip.downcase

      if mode.empty?
        UI.display_info("CW default: #{default_cw_mode}")
        UI.display_info("Available: #{VALID_CW_MODES.join(', ')}")
        return
      end

      unless VALID_CW_MODES.include?(mode)
        UI.display_error("Invalid CW mode: #{mode}")
        UI.display_info("Available: #{VALID_CW_MODES.join(', ')}")
        return
      end

      @default_cw_open = (mode == 'open')
      save_preferences
      UI.display_success("CW default set to: #{default_cw_mode}")
      UI.display_info('You can still toggle each post with :cw <id|$n>')
    end

    def handle_instance(args)
      arg = args.to_s.strip

      if arg.empty? || arg == 'current'
        UI.display_info("Current instance: #{@api.instance_url}")
        return
      end

      if arg == 'list'
        list = EarthquakeMastodon::Config.list_credentials
        if list.empty?
          UI.display_info('No saved instances')
          return
        end

        UI.display_info('Saved instances:')
        list.each do |entry|
          puts "  - #{entry[:key]} (#{entry[:instance_url]})"
        end
        return
      end

      target = arg.sub(/^use\s+/, '').sub(/^add\s+/, '')
      switch_instance(target)
    end

    def switch_instance(target)
      if target.nil? || target.strip.empty?
        UI.display_error('Usage: :instance <list|current|key_or_url>')
        return
      end

      creds = EarthquakeMastodon::Config.load_credentials(target)
      if creds.nil?
        UI.display_info("Instance not found in saved list: #{target}")
        UI.display_info('Registering a new instance...')

        token = UI.prompt('Access Token: ').to_s.strip
        if token.empty?
          UI.display_error('Access token is required')
          return
        end

        EarthquakeMastodon::Config.save_credentials(target, token)
        creds = EarthquakeMastodon::Config.load_credentials(target)
        if creds.nil?
          UI.display_error('Failed to save instance credentials')
          return
        end
      end

      instance = creds['instance_url'] || creds[:instance_url]
      token = creds['access_token'] || creds[:access_token]

      auth_retry = 0
      begin
        new_api = EarthquakeMastodon::API.new(instance, token)
        user = new_api.verify_credentials

        stop_streaming if streaming_running?

        @api = new_api
        @current_user_id = user['id']&.to_s
        @current_user_acct = user['acct']&.to_s
        clear_status_cache

        UI.display_success("Switched instance: #{instance}")
        UI.display_info("Logged in as @#{@current_user_acct}")
      rescue EarthquakeMastodon::AuthenticationError
        if auth_retry < 1
          UI.display_info("Access token is invalid for #{instance}")
          new_token = UI.prompt('New Access Token: ').to_s.strip
          if new_token.empty?
            UI.display_error('Access token is empty')
            return
          end

          EarthquakeMastodon::Config.save_credentials(instance, new_token)
          token = new_token
          auth_retry += 1
          retry
        end

        UI.display_error('Invalid access token')
      end
    end

    def clear_status_cache
      @timeline_cache = []
      @id_map_mutex.synchronize do
        @internal_to_status_id.clear
        @status_id_to_internal.clear
        @status_id_to_status.clear
        @internal_id_order.clear
        @next_internal_id = 1
        @toggled_cw_status_ids.clear
      end
    end

    def handle_stream(args = nil)
      subcommand = args.to_s.strip.downcase

      case subcommand
      when '', 'on', 'start', 'home'
        start_streaming('home')
      when 'local'
        start_streaming('local')
      when 'public'
        start_streaming('public')
      when 'off', 'stop'
        stop_streaming
      when 'status'
        if streaming_running?
          UI.display_info("Stream is running (#{@current_stream_type})")
        else
          UI.display_info('Stream is stopped')
        end
      else
        UI.display_error("Usage: :stream [home|local|public|on|off|status]")
      end
    end

    def extract_id(id_str)
      raise 'Please specify a status ID (e.g. :favorite $12)' if id_str.nil? || id_str.strip.empty?

      # $xx 形式の内部ID
      if id_str.start_with?('$')
        internal_id = id_str
        status_id = @id_map_mutex.synchronize { @internal_to_status_id[internal_id] }
        raise "Unknown internal ID: #{internal_id}" if status_id.nil?

        return status_id
      end

      id_str
    end

    def register_internal_id(status)
      target_status = status['reblog'].is_a?(Hash) ? status['reblog'] : status
      status_id = target_status['id']
      return nil if status_id.nil?

      status_id = status_id.to_s

      @id_map_mutex.synchronize do
        existing = @status_id_to_internal[status_id]
        if existing
          @status_id_to_status[status_id] = target_status
          return existing
        end

        internal_id = "$#{@next_internal_id}"
        @next_internal_id += 1

        @internal_to_status_id[internal_id] = status_id
        @status_id_to_internal[status_id] = internal_id
        @status_id_to_status[status_id] = target_status
        @internal_id_order << internal_id

        compact_internal_ids_if_needed

        internal_id
      end
    end

    def compact_internal_ids_if_needed
      while @internal_id_order.length > INTERNAL_ID_MAX
        oldest_internal_id = @internal_id_order.shift
        oldest_status_id = @internal_to_status_id.delete(oldest_internal_id)
        if oldest_status_id
          @status_id_to_internal.delete(oldest_status_id)
          @status_id_to_status.delete(oldest_status_id)
        end
      end
    end

    def reply_visibility(reply_to_id)
      status = @id_map_mutex.synchronize { @status_id_to_status[reply_to_id.to_s] }
      status ||= @api.get_status(reply_to_id)

      visibility = status['visibility'].to_s
      return 'public' if visibility.empty?

      visibility
    rescue StandardError
      @default_visibility
    end

    def cw_open_for_status?(status)
      status_id = status_id_for_display(status)
      return @default_cw_open if status_id.nil?

      cw_open_for_status_id?(status_id)
    end

    def cw_open_for_status_id?(status_id)
      @id_map_mutex.synchronize do
        toggled = @toggled_cw_status_ids.include?(status_id.to_s)
        toggled ? !@default_cw_open : @default_cw_open
      end
    end

    def default_cw_mode
      @default_cw_open ? 'open' : 'close'
    end

    def status_id_for_display(status)
      target_status = status['reblog'].is_a?(Hash) ? status['reblog'] : status
      target_status['id']&.to_s
    rescue StandardError
      nil
    end

    def streaming_running?
      !@streaming_thread.nil? && @streaming_thread.alive?
    end

    def start_streaming(stream_type = 'home')
      if streaming_running?
        UI.display_info('Stream is already running')
        return
      end

      unless %w[home local public].include?(stream_type)
        UI.display_error("Unknown stream type: #{stream_type}")
        UI.display_info("Available: home, local, public")
        return
      end

      @current_stream_type = stream_type
      UI.display_info("Starting #{stream_type} stream in background...")
      streaming = Streaming.new(@api.streaming_url(stream_type))

      streaming.on('update') do |status|
        async_output do
          if status.is_a?(Hash) && status['account'] && status['content']
            internal_id = register_internal_id(status)
            UI.display_status(
              status,
              internal_id: internal_id,
              current_user_id: @current_user_id,
              current_user_acct: @current_user_acct,
              cw_open: cw_open_for_status?(status)
            )
          else
            UI.display_info('Received update event')
          end
        end
      end

      streaming.on('status.update') do |status|
        async_output do
          if status.is_a?(Hash) && status['account'] && status['content']
            internal_id = register_internal_id(status)
            UI.display_status(
              status,
              internal_id: internal_id,
              current_user_id: @current_user_id,
              current_user_acct: @current_user_acct,
              cw_open: cw_open_for_status?(status)
            )
          else
            UI.display_info('Received status.update event')
          end
        end
      end

      streaming.on('notification') do |notification|
        async_output do
          status_ref = nil
          if notification.is_a?(Hash) && notification['status'].is_a?(Hash)
            status_ref = register_internal_id(notification['status'])
          end
          UI.display_notification(notification, status_ref: status_ref)
        end
      end

      streaming.on('delete') do |status_id|
        async_output { UI.display_info("Status deleted: #{status_id}") }
      end

      streaming.on('*') do |event, _payload|
        unless %w[update status.update notification delete].include?(event)
          async_output { UI.display_info("Received event: #{event}") }
        end
      end

      @streaming_thread = Thread.new do
        Thread.current.report_on_exception = false
        begin
          streaming.connect
        rescue StandardError => e
          UI.display_error("Stream error: #{e.message}")
        end
      end

      UI.display_info('Stream started. You can run other commands now. (:stream off to stop)')
    end

    def stop_streaming
      unless streaming_running?
        UI.display_info('Stream is not running')
        return
      end

      @streaming_thread.kill
      @streaming_thread = nil
      UI.display_info('Stream stopped')
    end

    def async_output
      @output_mutex.synchronize do
        buffer = current_line_buffer
        clear_current_input_line
        yield
        redraw_prompt_with_buffer(buffer)
      end
    end

    def current_line_buffer
      Readline.line_buffer.to_s
    rescue StandardError
      ''
    end

    def clear_current_input_line
      $stdout.print("\r\e[2K")
      $stdout.flush
    end

    def redraw_prompt_with_buffer(buffer)
      $stdout.print("⚡ #{buffer}")
      $stdout.flush
    end

    def print_prompt
      # プロンプトは Readline で表示
    end

    def save_preferences
      prefs = {
        'default_visibility' => @default_visibility,
        'default_cw_open' => @default_cw_open
      }
      EarthquakeMastodon::Config.save_preferences(prefs)
    end
  end
end
