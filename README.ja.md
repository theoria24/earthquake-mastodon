# Earthquake Mastodon

[English](README.md) | [日本語](README.ja.md)

[jugyo/earthquake](https://github.com/jugyo/earthquake) に着想を得た、ターミナル向け Mastodon クライアントです。

**Earthquake Mastodon** は、ターミナルならではの軽快さと操作性を活かして、タイムライン閲覧・投稿・各種リアクションを快適に行えるよう設計されています。

## デモ

![Earthquake Mastodon Demo](https://github.com/user-attachments/assets/80e0de9a-2c7c-4b8b-a87f-4f09c48392cc)

## 特長

- 🚀 **複数インスタンス対応** - 複数の Mastodon インスタンスを保存して素早く切り替え
- 📡 **リアルタイムストリーミング** - ホーム / ローカル / 公開タイムラインをライブ受信
- 🔐 **認証情報の管理** - インスタンスごとのトークンを保存して再利用
- 💬 **基本操作を網羅** - 投稿・返信・お気に入り・ブースト・削除に対応
- 🚨 **CW対応** - CW付き投稿、投稿ごとの開閉、デフォルト表示モードの切り替え
- 🔗 **参照ID操作** - `$1`, `$2` のような内部参照IDで素早く操作
- ⚙️ **設定の永続化** - 公開範囲やCWモードを再起動後も維持
- 📎 **添付対応** - 添付URLの表示とオープン
- 🔔 **通知表示** - 最新通知を取得・確認

## インストール

```bash
git clone https://github.com/theoria24/earthquake-mastodon.git
cd earthquake-mastodon
bundle install
```

## はじめかた

### 1. アクセストークンを作成

Mastodon インスタンスで以下を行ってください。

1. **設定 → 開発 → 新しいアプリケーション** を開く
2. アプリ名を入力（例: `Earthquake Mastodon`）
3. 次のスコープを付与
   - `read:statuses`
   - `read:accounts`
   - `read:notifications`
   - `write:statuses`
   - `write:favourites`
4. 保存後、発行されたアクセストークンを控える

### 2. クライアント起動

```bash
bundle exec bin/earthquake-mastodon
```

初回起動時に以下を入力します。

- **Mastodon Instance**（例: `mastodon.social`）
- **Access Token**（上で作成したトークン）

インスタンスを指定して起動することもできます。

```bash
bundle exec bin/earthquake-mastodon mastodon.social
```

未登録インスタンスの場合は、その場でトークン入力して登録できます。

## クイックスタート

```text
⚡ :recent home          # ホームTLを表示
⚡ :stream home          # ホームTLをリアルタイム受信
⚡ :toot Hello world     # 投稿
⚡ :reply $1 Great!      # 1件目へ返信
⚡ :notifications        # 通知確認
⚡ :exit                 # 終了
```

## コマンド

### タイムライン / ストリーム

- `:recent [home|local|public|@acct] [limit]` - 最近の投稿を取得（既定: home, 10件）
- `:stream [home|local|public]` - バックグラウンドでストリーミング開始
- `:stream off` - ストリーミング停止
- `:stream status` - ストリーミング状態確認

### 投稿

- `:toot <text>` - デフォルト公開範囲で投稿
- `:toot_as <visibility> <text>` - 公開範囲指定で投稿（public/unlisted/private/direct）
- `:toot_cw <cw_text> | <text>` - CW付き投稿
- `:vis [visibility]` - デフォルト公開範囲の表示/変更

### リアクション

- `:reply <id|$n> <text>` - 返信（返信先の公開範囲を継承）
- `:favorite <id|$n>` - お気に入り
- `:unfavorite <id|$n>` - お気に入り解除
- `:boost <id|$n>` - ブースト
- `:unboost <id|$n>` - ブースト解除
- `:delete <id|$n>` - 投稿削除

### CW

- `:cw <id|$n>` - 投稿ごとのCW表示をトグル
- `:cw_mode [open|close]` - CWデフォルト表示モード設定

### 情報表示

- `:show <id|$n>` - 投稿詳細表示
- `:profile <id|$n|@acct>` - プロフィール表示
- `:attachments <id|$n>` - 添付一覧表示
- `:attachments_open <id|$n> [index]` - 添付URLを開く
- `:notifications [limit]` - 通知表示

### インスタンス管理

- `:instance list` - 保存済みインスタンス一覧
- `:instance current` - 現在の接続先を表示
- `:instance <key_or_url>` - インスタンス切り替え（未登録なら登録して切り替え）

### その他

- `:help` - ヘルプ表示
- `:exit` - 終了

## 参照ID（$n）

`recent` や stream で表示された投稿には `$1`, `$2` のような参照IDが付きます。

```text
⚡ :recent home 5
$1 Alice - "Hello!"
$2 Bob - "Mastodon is great"

⚡ :reply $1 Hi Alice!
⚡ :favorite $2
```

## 保存されるデータ

`~/.earthquake-mastodon/` に以下が保存されます。

- `credentials.json` - インスタンスURLとアクセストークン
- `config.json` - デフォルト公開範囲、CWモードなどの設定

これらには機密情報が含まれるため、安全に管理してください。

## 必要スコープ

最低限、次のスコープが必要です。

- `read:statuses`
- `read:accounts`
- `read:notifications`
- `write:statuses`
- `write:favourites`

## トラブルシューティング

### `This action is outside the authorized scopes`

必要スコープ付きでアクセストークンを再発行してください。

### `Invalid access token`

再起動時または `:instance <name>` 実行時のプロンプトで、正しいトークンを再入力してください。

### ストリーミングが来ない

```text
⚡ :stream status
⚡ :stream off
⚡ :stream home
```

上記で再接続を試し、必要に応じてネットワーク状態とトークンスコープを確認してください。

## コントリビュート

Issue / Pull Request は歓迎です。

## 謝辞

Earthquake Mastodon は、ターミナル向けクライアントとして先駆的な [jugyo/earthquake](https://github.com/jugyo/earthquake) から大きな影響を受けています。素晴らしいアイデアと実装を公開してくださった作者に、心から感謝します。

## AI 利用について

このプロジェクトでは、開発時に AI 支援を利用しています。

- ツール: GitHub Copilot
- モデル: GPT-5.3-Codex
- 補足: 最終的な設計判断、コードレビュー、動作確認はメンテナーが実施しています。

## ライセンス

MIT License. 詳細は [LICENSE](LICENSE) を参照してください。
