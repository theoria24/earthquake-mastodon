# Earthquake Mastodon

[English](README.md) | [日本語](README.ja.md)

A powerful terminal-based Mastodon client inspired by [jugyo/earthquake](https://github.com/jugyo/earthquake).

**Earthquake Mastodon** brings the speed and elegance of terminal-based social networking to Mastodon, allowing you to read timelines, post, and interact with the fediverse entirely from your terminal.

## Demo

![Earthquake Mastodon Demo](https://github.com/user-attachments/assets/80e0de9a-2c7c-4b8b-a87f-4f09c48392cc)

## Features

- 🚀 **Multiple Instance Support** - Seamlessly switch between different Mastodon instances
- 📡 **Real-time Streaming** - Receive live updates from your chosen timeline (home, local, or public)
- 🔐 **Multiple Authentication** - Save and manage credentials for multiple instances
- 💬 **Full Interaction** - Post, reply, favorite, boost, and delete toots
- 🚨 **Content Warnings** - Post with CW (Content Warning) and toggle CW display mode
- 🔗 **Quick References** - Use `$1`, `$2`, etc. to reference recent toots in commands
- ⚙️ **Persistent Preferences** - Your settings (visibility, CW mode) are saved across sessions
- 📎 **Attachment Support** - View and open attached media
- 🔔 **Notifications** - Check your latest notifications

## Installation

Clone the repository and install dependencies:

```bash
git clone https://github.com/theoria24/earthquake-mastodon.git
cd earthquake-mastodon
bundle install
```

## Getting Started

### 1. Generate an Access Token

Before running the client, create an access token in your Mastodon instance:

1. Open your Mastodon instance and go to **Settings → Development → New Application**
2. Give it a name (e.g., "Earthquake Mastodon")
3. Grant the following scopes:
   - `read:statuses`
   - `read:accounts`
   - `read:notifications`
   - `write:statuses`
   - `write:favourites`
4. Save and copy your access token

### 2. Launch the Client

```bash
bundle exec bin/earthquake-mastodon
```

First launch will prompt you for:
- **Mastodon Instance** - Your instance URL (e.g., `mastodon.social`)
- **Access Token** - The token you generated above

You can also specify an instance directly:

```bash
bundle exec bin/earthquake-mastodon mastodon.social
```

If the instance is not saved yet, you'll be prompted to register it with a token.

## Quick Start

Once running, try these commands:

```text
⚡ :recent home          # Show home timeline
⚡ :stream home          # Start real-time home stream
⚡ :toot Hello world     # Post a toot
⚡ :reply $1 Great!      # Reply to the first toot in buffer
⚡ :notifications        # Check notifications
⚡ :exit                 # Exit
```

## Commands

### Timeline & Streaming

- `:recent [home|local|public|@acct] [limit]` - Fetch recent toots (default: home, 10 toots)
- `:stream [home|local|public]` - Start streaming real-time updates in background
- `:stream off` - Stop streaming
- `:stream status` - Show streaming status

### Posting

- `:toot <text>` - Post with default visibility
- `:toot_as <visibility> <text>` - Post with specific visibility (public/unlisted/private/direct)
- `:toot_cw <cw_text> | <text>` - Post with Content Warning
- `:vis [visibility]` - Show/set default visibility

### Interactions

- `:reply <id|$n> <text>` - Reply to a toot (inherits visibility from the replied toot)
- `:favorite <id|$n>` - Add to favorites
- `:unfavorite <id|$n>` - Remove from favorites
- `:boost <id|$n>` - Reblog/boost
- `:unboost <id|$n>` - Remove boost
- `:delete <id|$n>` - Delete your toot

### Content Warnings

- `:cw <id|$n>` - Toggle CW display for a toot
- `:cw_mode [open|close]` - Set default CW display mode

### Information

- `:show <id|$n>` - Show toot details
- `:profile <id|$n|@acct>` - Show user profile
- `:attachments <id|$n>` - List attachments
- `:attachments_open <id|$n> [index]` - Open an attachment URL
- `:notifications [limit]` - Show recent notifications

### Account & Instance Management

- `:instance list` - List saved instances
- `:instance current` - Show current instance
- `:instance <key_or_url>` - Switch to an instance (saves new ones automatically)

### Other

- `:help` - Show available commands
- `:exit` - Exit the client

## Reference IDs

Recent toots are automatically numbered with `$1`, `$2`, etc. Use these for quick commands:

```text
⚡ :recent home 5
$1 Alice - "Hello!"
$2 Bob - "Mastodon is great"

⚡ :reply $1 Hi Alice!
⚡ :favorite $2
```

## Data Storage

Credentials and preferences are stored in `~/.earthquake-mastodon/`:

- `credentials.json` - Mastodon instance URLs and access tokens
- `config.json` - Your settings (default visibility, CW mode)

**These files are NOT version controlled and contain sensitive data.** Keep them safe.

## Required Scopes

Ensure your access token has at least these scopes:

- `read:statuses` - Read posts
- `read:accounts` - Read account information
- `read:notifications` - Read notifications
- `write:statuses` - Post and reply
- `write:favourites` - Favorite posts

## Troubleshooting

### "This action is outside the authorized scopes"

You need to regenerate your access token with the correct scopes. See the [Getting Started](#getting-started) section.

### "Invalid access token"

Re-run the client. You'll be prompted to enter a valid token, or use `:instance <name>` to re-authenticate.

### Streaming not working

Try these steps:

```text
⚡ :stream status         # Check if streaming is active
⚡ :stream off            # Stop the stream
⚡ :stream home           # Restart it
```

If the problem persists, check your network connection and ensure your token has `read:statuses` scope.

## Contributing

Contributions are welcome! Feel free to open issues or pull requests.

## Acknowledgments

Earthquake Mastodon is inspired by [jugyo/earthquake](https://github.com/jugyo/earthquake), the original fast and lightweight Twitter client for the terminal. We extend our gratitude to its creator for pioneering this elegant approach to social media interaction.

## AI Assistance

This project was developed with AI assistance.

- Tool: GitHub Copilot
- Model: GPT-5.3-Codex
- Note: Final design decisions, code review, and validation were performed by the maintainer.

## License

MIT License. See [LICENSE](LICENSE) for details.

---

Enjoy tootting from your terminal! 🎉
