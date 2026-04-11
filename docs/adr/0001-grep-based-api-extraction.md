# ADR-0001: grep-based API Extraction over MCP Server

## Status

Accepted

## Date

2026-04-11

## Context

AI コーディングアシスタント（Claude Code 等）が社内ライブラリの API を認識できない問題に対し、2 つのアプローチが検討された:

### アプローチ A: MCP サーバー（mcp-context7local）

Model Context Protocol でドキュメントサーバーを構築する。Nim + gennethleia アクターフレームワークで実装を開始したが、以下の理由で開発が停止:

1. **MCP SDK 依存の破綻** — mcp-nim-sdk のビルドが失敗し、スタブ実装で代替
2. **アクターフレームワーク未統合** — gennethleia のメッセージ型が未定義のままコンパイル不能
3. **過剰設計** — HTTP/SSE トランスポート、バージョン管理、認証機構を計画したが、実際の需要は「API シグネチャを読む」だけ
4. **メンテナンスコスト** — MCP プロトコルのバージョン追随、サーバープロセス管理が継続的に必要

### アプローチ B: grep + ファイル生成

ソースコードから `grep` で公開 API シグネチャを抽出し、マークダウンファイルとして `~/.context7/` に配置する。Claude Code は `Read` ツールで直接ファイルを読む。

## Decision

**アプローチ B（grep ベースの静的ファイル生成）を採用する。**

### 根拠

1. **AI アシスタントが必要とするのはテキスト** — MCP プロトコルは不要。ファイルを Read できれば十分
2. **依存関係ゼロ** — bash, grep, find のみ。ランタイムもサーバーも不要
3. **メンテナンスコストゼロ** — grep パターンは言語構文が変わらない限り安定
4. **23 言語を 1 スクリプトで対応** — 各言語の公開 API マーカーは grep で判別可能

### 公開 API マーカーの普遍性

ほぼ全ての言語に「公開 API」を示す構文マーカーが存在する:

| パターン | 言語 |
|----------|------|
| `*` エクスポートマーカー | Nim |
| `pub` キーワード | Rust, Zig |
| 大文字先頭 | Go |
| `export` キーワード | TypeScript, Julia |
| `public` キーワード | Java, C#, Swift, Kotlin, PHP |
| `_` プレフィックスなし | Python, Dart |
| `def`（非 `defp`） | Elixir |

この規則性により、AST パーサーなしに grep だけで公開 API を高精度に抽出できる。

## Consequences

### Positive

- セットアップ 1 分（curl + chmod）
- 100 プロジェクト 20 秒で同期
- Claude Code スキルとして `/context7local` で即座にアクセス可能
- cron で自動同期すればメンテナンス不要

### Negative

- 静的スナップショット（リアルタイム検索なし）
- grep ベースのため関数本体やドキュメントコメントは抽出しない
- マクロ生成コードや動的 API は検出不可

### Neutral

- MCP サーバーが必要になった場合、このツールの出力を MCP レスポンスとして配信するラッパーを書けば共存可能

## Related

- Context7 SaaS — 公開ライブラリ向け（補完関係）
- mcp-context7local (旧) — MCP サーバーアプローチ（本 ADR で棄却）
