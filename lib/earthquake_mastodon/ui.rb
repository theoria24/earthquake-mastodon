require 'io/console'
require 'json'
require 'cgi'
require 'time'

module EarthquakeMastodon
  class UI
    COLORS = {
      reset: "\e[0m",
      bold: "\e[1m",
      dim: "\e[2m",
      red: "\e[31m",
      green: "\e[32m",
      yellow: "\e[33m",
      blue: "\e[34m",
      magenta: "\e[35m",
      cyan: "\e[36m"
    }

    def self.colored(text, color)
      "#{COLORS[color]}#{text}#{COLORS[:reset]}"
    end

    def self.prompt(message)
      print message
      $stdin.gets.chomp
    end

    def self.display_status(status, internal_id: nil, current_user_id: nil, current_user_acct: nil, cw_open: false)
      puts ""
      boosted = status['reblog'].is_a?(Hash)
      target_status = boosted ? status['reblog'] : status
      own_post = own_post?(target_status, current_user_id: current_user_id, current_user_acct: current_user_acct)
      marker = own_post ? colored('▍', :magenta) : colored('│', :dim)

      account = target_status['account'] || {}
      screen_name = account['display_name'].to_s.strip
      acct = account['acct'].to_s
      created_at = target_status['created_at'] || status['created_at']
      visibility = target_status['visibility'].to_s
      visibility_mark = visibility_icon(visibility)
      localized_time = format_time(created_at)

      header_name = screen_name.empty? ? "(no name)" : screen_name
      header = "#{header_name} (@#{acct})"
      puts "#{marker} " + colored(header, :bold) + " " + colored("#{visibility_mark} #{localized_time}", :dim)

      if boosted
        booster = status['account'] || {}
        booster_name = booster['display_name'].to_s.strip
        booster_acct = booster['acct'].to_s
        booster_label = booster_name.empty? ? "(no name)" : booster_name
        puts "#{marker} " + colored("🔁 Boosted by #{booster_label} (@#{booster_acct})", :green)
      end
      
      cw_text = target_status['spoiler_text'].to_s
      has_cw = !cw_text.empty?

      if has_cw
        puts "#{marker} " + colored("⚠ CW: #{cw_text}", :yellow)
      end

      content = format_content(target_status['content'])
      if has_cw && !cw_open
        hint_id = internal_id || target_status['id']
        puts "#{marker} " + colored("CW content is hidden (:cw #{hint_id} to toggle)", :dim)
      else
        display_prefixed_block(content, marker)
      end
      
      media = target_status['media_attachments'] || []
      if media.any?
        label = media.length == 1 ? 'attachment' : 'attachments'
        puts "#{marker} " + colored("📎 #{media.length} #{label}", :dim)
      end

      puts "#{marker} " + colored("❤️ #{target_status['favourites_count']}", :red) + " " +
           colored("🔄 #{target_status['reblogs_count']}", :green) + " " +
           colored("💬 #{target_status['replies_count']}", :blue) + " " +
         colored("ID: #{target_status['id']}", :dim) + " " +
         colored("Ref: #{internal_id}", :yellow)
    end

    def self.display_prefixed_block(text, marker)
      lines = text.to_s.split("\n", -1)
      if lines.empty?
        puts "#{marker}"
        return
      end

      lines.each do |line|
        puts "#{marker} #{line}"
      end
    end

    def self.own_post?(status, current_user_id: nil, current_user_acct: nil)
      account = status['account'] || {}
      status_user_id = account['id']&.to_s
      status_acct = account['acct']&.to_s

      return true if !current_user_id.nil? && status_user_id == current_user_id.to_s
      return true if !current_user_acct.nil? && status_acct == current_user_acct.to_s

      false
    end

    def self.format_content(html)
      text = html.to_s
      # 段落境界を先に2改行へ変換（</p><p> が 1 改行に潰れないようにする）
      text = text.gsub(%r{</p>\s*<p[^>]*>}i, "\n\n")
      text = text.gsub(%r{<br\s*/?>}i, "\n")
      text = text.gsub(%r{</p>}i, "\n")
      text = text.gsub(%r{<p[^>]*>}i, "")
      text = text.gsub(%r{</(div|blockquote|pre|li|ul|ol|h[1-6])>}i, "\n")
      text = text.gsub(/<[^>]*>/, '')
      text = CGI.unescapeHTML(text)
      text = text.gsub(/\r\n?/, "\n")
      text = text.gsub(/\u00A0/, ' ')
      text = text.gsub(/\n{4,}/, "\n\n\n")
      text.strip
    end

    def self.visibility_icon(visibility)
      case visibility
      when 'public'
        '🌏'
      when 'unlisted'
        '🌙'
      when 'private'
        '🔒'
      when 'direct'
        '✉️'
      else
        '❓'
      end
    end

    def self.format_time(time_str)
      return '' if time_str.nil? || time_str.to_s.empty?

      t = Time.parse(time_str.to_s)
      t.getlocal.strftime('%Y/%m/%d %H:%M:%S %Z')
    rescue StandardError
      time_str.to_s
    end

    def self.display_timeline(statuses, current_user_id: nil, current_user_acct: nil, cw_open_resolver: nil)
      puts colored("=" * 80, :bold)
      puts colored("Timeline", :bold)
      puts colored("=" * 80, :bold)
      
      statuses.each do |status|
        internal_id = block_given? ? yield(status) : nil
        cw_open = cw_open_resolver ? cw_open_resolver.call(status) : false

        display_status(
          status,
          internal_id: internal_id,
          current_user_id: current_user_id,
          current_user_acct: current_user_acct,
          cw_open: cw_open
        )
      end
    end

    def self.display_profile(account)
      name = account['display_name'].to_s.strip
      name = '(no name)' if name.empty?
      acct = account['acct'].to_s

      puts colored('=' * 80, :bold)
      puts colored("#{name} (@#{acct})", :bold)
      puts colored('=' * 80, :bold)

      note = format_content(account['note'])
      puts note unless note.empty?

      puts ""
      puts colored("Followers: #{account['followers_count']}", :cyan) + " " +
           colored("Following: #{account['following_count']}", :cyan) + " " +
           colored("Posts: #{account['statuses_count']}", :cyan)
      puts colored("Profile: #{account['url']}", :dim) if account['url']
    end

    def self.display_notification(notification, status_ref: nil)
      account = notification['account'] || {}
      name = account['display_name'].to_s.strip
      name = '(no name)' if name.empty?
      acct = account['acct'].to_s
      type = notification['type'].to_s
      created_at = format_time(notification['created_at'])
      label, color, type_text = notification_style(type)
      marker = colored('│', color)

      puts ""
      puts "#{marker} " + colored("#{label} #{type_text}", color) + " " + colored(created_at, :dim)
      puts "#{marker} " + colored("#{name} (@#{acct})", :bold)

      status = notification['status']
      if status.is_a?(Hash)
        content = format_content(status['content'])
        display_snippet_lines(content, marker)
      end

      puts "#{marker} " + colored("Ref: #{status_ref}", :yellow) if status_ref
    end

    def self.display_snippet_lines(text, marker, max_lines: 3, max_width: 140, prefix: '')
      lines = text.to_s.split("\n").map(&:strip).reject(&:empty?)
      return if lines.empty?

      lines.first(max_lines).each do |line|
        snippet = line.length > max_width ? "#{line[0, max_width]}..." : line
        puts "#{marker} #{prefix}#{snippet}"
      end
    end

    def self.notification_style(type)
      case type
      when 'mention'
        ['💬', :cyan, 'Mention']
      when 'favourite'
        ['❤️', :red, 'Favorited']
      when 'reblog'
        ['🔁', :green, 'Boosted']
      when 'follow'
        ['➕', :blue, 'Followed']
      when 'follow_request'
        ['🙋', :yellow, 'Follow Request']
      when 'poll'
        ['📊', :magenta, 'Poll']
      when 'status'
        ['📝', :green, 'Status']
      when 'update'
        ['✏️', :yellow, 'Updated']
      when 'admin.sign_up', 'admin.report'
        ['⚠️', :red, type]
      else
        ['🔔', :magenta, type]
      end
    end

    def self.display_help
      puts colored("Earthquake Mastodon - Help", :bold)
      puts ""
      puts colored("Commands:", :bold)
      puts "  :toot <text>       - Post a new toot"
      puts "  :toot_cw <cw> | <text> - Post a toot with CW"
      puts "  :toot_as <vis> <text> - Post with visibility"
      puts "  :vis [vis]         - Show or set default visibility"
      puts "  :recent [target] [n] - Recent posts (home|local|public|@acct)"
      puts "  :favorite <id|$n>  - Favorite a toot"
      puts "  :unfavorite <id|$n>- Unfavorite a toot"
      puts "  :boost <id|$n>     - Boost a toot"
      puts "  :unboost <id|$n>   - Unboost a toot"
      puts "  :delete <id|$n>    - Delete a toot"
      puts "  :reply <id|$n> <text> - Reply to a toot"
      puts "  :show <id|$n>      - Show full status details"
      puts "  :attachments <id|$n> - Show attachment URLs"
      puts "  :attachments_open <id|$n> [n] - Open attachment URL"
      puts "  :profile <id|$n|@acct> - Show author's profile"
      puts "  :notifications [n] - Show recent notifications"
      puts "  :cw <id|$n>        - Toggle CW open/close"
      puts "  :cw_mode [mode]    - CW default mode (open|close)"
      puts "  :instance list     - List saved instances"
      puts "  :instance current  - Show current instance"
      puts "  :instance <arg>    - Switch if known, add if unknown"
      puts "  :stream [type]     - Start streaming (home|local|public)"
      puts "  :stream off        - Stop streaming"
      puts "  :stream status     - Show streaming status"
      puts "  :help              - Show this help"
      puts "  :exit              - Exit"
      puts ""
      puts "  Tip: Use Ref (e.g. $12) shown in each post"
      puts ""
    end

    def self.display_error(message)
      puts colored("ERROR: #{message}", :red)
    end

    def self.display_success(message)
      puts colored("✓ #{message}", :green)
    end

    def self.display_info(message)
      puts colored("ℹ #{message}", :blue)
    end

    def self.clear
      system('clear') || system('cls')
    end

    def self.prompt_credentials
      puts colored("Earthquake Mastodon Setup", :bold)
      puts ""
      
      instance = prompt("Mastodon Instance (e.g., mastodon.social): ")
      token = prompt("Access Token: ")
      
      { instance_url: instance, access_token: token }
    end
  end
end
