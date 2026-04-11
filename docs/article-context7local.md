# AIコーディングアシスタントに社内ライブラリのAPIを教える最も簡単な方法

## TL;DR

`grep` と `find` だけで社内ライブラリの公開APIシグネチャを抽出し、`~/.context7/` に置くだけ。MCP サーバーもクラウドサービスも不要。Claude Code が自然に読める。

```bash
# これだけ
context7local sync --source-dir ~/myorg/sources
# → 100プロジェクトのAPIが ~/.context7/ に生成される（約20秒）
```

## 問題: AI は社内ライブラリを知らない

Claude Code や Cursor などのAIコーディングアシスタントは、npm や PyPI で公開されているライブラリのドキュメントにはアクセスできる。しかし**社内ライブラリの API は見えない**。

これが現実に引き起こす問題:

```
あなた: interpretation-graph の Node にラベルを追加する関数を使って
Claude: addLabel(node, "text") のような関数を作りましょう
実際:   addNode*(ig, Node(label: "text")) が正しいAPI
```

AIが存在しない関数名を生成し、型を間違え、既存のユーティリティを知らずに再実装する。プロジェクトが100個あれば、この問題は毎日発生する。

## 既存の解決策とその限界

### Context7 (SaaS)

[Context7](https://context7.com) は公開ライブラリのドキュメントをAIに提供するSaaS。`/context7 react useEffect` のように使える。しかし**社内ライブラリは対象外**。

### MCP サーバー

Model Context Protocol で自前のドキュメントサーバーを立てる方法。正解だが、実装・運用コストが高い:

- サーバープロセスの管理
- ドキュメントの登録・更新API
- プロトコルの実装・バージョン追随
- セキュリティ設定

実際に筆者も MCP サーバーを作りかけたが、**依存関係の問題とメンテナンスコストで開発が停止**した。

### nim doc / rustdoc / JSDoc

言語標準のドキュメント生成ツール。HTML を生成するため、AIアシスタントが直接読むには不向き。

## 発想の転換: サーバーは要らなかった

AI コーディングアシスタントに必要なのは**関数シグネチャのテキスト**だけ。HTML でも JSON でも MCP でもない。Claude Code は `Read` ツールでローカルファイルを直接読める。

必要なのは:
1. ソースコードから公開シグネチャを抽出する（`grep`）
2. プロジェクトごとにマークダウンファイルに書き出す（`echo`）
3. AIが読める場所に置く（`~/.context7/`）

**MCP サーバーの10%のコードで、100%のユースケースをカバーできた。**

## context7local の仕組み

### 抽出の実際

各言語で「公開API」を示すパターンは明確:

| 言語 | 公開APIの判別パターン |
|------|----------------------|
| Nim | `proc name*(`  — `*` が公開マーカー |
| Rust | `pub fn`, `pub struct` |
| Go | 大文字で始まる関数・型名 |
| Python | `def name(`（`_` プレフィックスなし）|
| TypeScript | `export` キーワード |

AST パーサーは不要。`grep` で十分。

```bash
# Nim の公開プロシージャを抽出
grep -n 'proc \|func ' src/*.nim | grep '\*('

# 結果:
# 8:proc graphDistance*(graph: InterpretationGraph, a, b: NodeId,
# 33:proc bfsDistances*(graph: InterpretationGraph, source: NodeId,
# 52:proc relevance*(graph: InterpretationGraph, a, b: NodeId,
```

### 出力例

```markdown
# interpretation-graph (nim) — API Reference
Updated: 2026-04-11

> Paraconsistent logic library using Belnap four-valued logic

## relevance/distance.nim
\```nim
8:proc graphDistance*(graph: InterpretationGraph, a, b: NodeId,
33:proc bfsDistances*(graph: InterpretationGraph, source: NodeId,
52:proc relevance*(graph: InterpretationGraph, a, b: NodeId,
\```

## types.nim
\```nim
5:  RelevanceConfig* = object
9:proc defaultRelevanceConfig*(): RelevanceConfig {.raises: [].} =
\```
```

Claude Code がこのファイルを Read すれば、`graphDistance` の存在とシグネチャを正確に知れる。

## セットアップ

### 前提条件

- bash（macOS / Linux 標準搭載）
- grep, find（標準ツール）
- Claude Code（スキル機能を使う場合）

他の依存関係は一切不要。Node.js も Python も Docker も要らない。

### Step 1: CLI のインストール

```bash
# GitHub からダウンロード
curl -o /usr/local/bin/context7local \
  https://raw.githubusercontent.com/jasagiri/claude-skill-context7local/main/bin/context7local
chmod +x /usr/local/bin/context7local

# 動作確認
context7local --version
# context7local 0.1.0
```

または git clone でローカルに配置:

```bash
git clone https://github.com/jasagiri/claude-skill-context7local.git
cd claude-skill-context7local
# パスを通す（.bashrc / .zshrc に追加）
export PATH="$(pwd):$PATH"
```

### Step 2: 初回同期

```bash
# モノレポのルートを指定
context7local sync --source-dir ~/myorg/sources

# 出力例:
# Synced 105 projects to /Users/you/.context7/
```

特定の言語だけ同期することもできる:

```bash
context7local sync --source-dir ~/myorg/sources --lang nim
context7local sync --source-dir ~/myorg/sources --lang rust
```

同期結果を確認:

```bash
# 一覧表示
context7local list
# interpretation-graph          (nim)        Paraconsistent logic library
# my-web-app                    (typescript) React dashboard
# auth-service                  (go)         OAuth2 authentication

# 特定プロジェクトの API を表示
context7local get interpretation-graph

# 横断検索
context7local search "HttpClient"
```

### Step 3: Claude Code スキルのインストール（オプション）

Claude Code 内で `/context7local` コマンドとして使うには、スキルを登録する:

```bash
# git clone 済みの場合（シンボリックリンク）
ln -s /path/to/claude-skill-context7local/skill ~/.claude/skills/context7local

# または直接コピー
mkdir -p ~/.claude/skills/context7local
curl -o ~/.claude/skills/context7local/SKILL.md \
  https://raw.githubusercontent.com/jasagiri/claude-skill-context7local/main/skill/SKILL.md
```

登録後、Claude Code 内で:

```
/context7local interpretation-graph      # ライブラリの API を表示
/context7local search parseJson          # 全プロジェクトから検索
```

### Step 4: CLAUDE.md への統合（推奨）

グローバルの `~/.claude/CLAUDE.md` に以下を追加すると、Claude Code がスキルを呼ばなくても自動的に内部ライブラリの API を参照する:

```markdown
## API Reference (内部ライブラリ参照)
`~/.context7/` に全エコシステムの公開 API シグネチャが格納されている:
- 依存ライブラリの API を確認する時: `Read ~/.context7/<library-name>.md`
- 同期: `context7local sync --source-dir ~/myorg/sources`
```

### Step 5: 自動同期の設定（オプション）

手動で `context7local sync` を実行する代わりに、自動同期を設定できる:

**方法 A: cron で定期同期**

```bash
# 毎日午前8時に同期
(crontab -l 2>/dev/null; echo "0 8 * * * context7local sync --source-dir ~/myorg/sources 2>/dev/null") | crontab -
```

**方法 B: git hook でコミット時に同期**

各リポジトリの `.git/hooks/post-commit` に追加:

```bash
#!/bin/bash
context7local sync --source-dir ~/myorg/sources 2>/dev/null &
```

**方法 C: 環境変数でデフォルトを設定**

`.bashrc` / `.zshrc` に追加:

```bash
export CONTEXT7_SOURCE="$HOME/myorg/sources"
export CONTEXT7_DIR="$HOME/.context7"
```

これにより `context7local sync` だけで同期される（`--source-dir` 不要）。

### ディレクトリ構成

セットアップ後のファイル構成:

```
~/.context7/                          # 生成された API リファレンス
├── interpretation-graph.md           # Nim ライブラリ
├── auth-service.md                   # Go サービス
├── my-web-app.md                     # TypeScript アプリ
└── ...                               # プロジェクト数分

~/.claude/skills/context7local/       # Claude Code スキル
└── SKILL.md

~/.claude/CLAUDE.md                   # Claude Code 設定（API Reference セクション追加）
```

### 対応言語

23言語に対応。言語の検出はビルドファイル（`*.nimble`, `Cargo.toml`, `go.mod` 等）で自動判定される:

| 言語 | 検出ファイル | 抽出パターン |
|------|-------------|-------------|
| Nim | `*.nimble` | `proc*/func*` (exported) |
| Python | `pyproject.toml` | `class`, `def` (public) |
| Rust | `Cargo.toml` | `pub fn/struct/enum/trait` |
| Go | `go.mod` | Uppercase functions/types |
| TypeScript | `package.json` | `export` declarations |
| Java | `pom.xml`, `build.gradle` | `public` members |
| Kotlin | `build.gradle` + `*.kt` | `class/fun` (public) |
| Swift | `Package.swift` | `public/open` members |
| C# | `*.csproj` | `public` members |
| Ruby | `Gemfile` | `class`, `def` (public) |
| Elixir | `mix.exs` | `def`, `@spec` |
| Scala | `*.sbt` | `class/trait/def` (public) |
| Dart | `pubspec.yaml` | No `_` prefix = public |
| Zig | `build.zig` | `pub fn/const` |
| C | `CMakeLists.txt` + `*.h` | Header declarations |
| C++ | `CMakeLists.txt` + `*.hpp` | Class/function declarations |
| Haskell | `*.cabal` | Type signatures, `data/class` |
| OCaml | `dune-project` | `.mli` interface files |
| Gleam | `gleam.toml` | `pub fn/type/const` |
| Egison | `*.egi` files | `def`, `matcher` |
| Lua | — | Module function patterns |
| PHP | `composer.json` | `public function/class` |
| Julia | `Project.toml` | `function`, `struct`, `export` |

## パフォーマンス

| 指標 | 値 |
|------|-----|
| 100プロジェクトの同期 | 約20秒 |
| 生成ファイル数 | プロジェクト数と同じ |
| 1プロジェクトあたりのサイズ | 数百行〜2000行 |
| 依存関係 | bash, grep, find（標準ツールのみ） |
| メンテナンスコスト | ゼロ（cron で自動同期） |

## MCP サーバーとの比較

| | context7local | MCP サーバー |
|---|---|---|
| セットアップ | 1分 | 30分〜数時間 |
| 依存関係 | bash のみ | 言語ランタイム + SDK |
| プロセス管理 | 不要（ファイル生成のみ） | デーモン管理が必要 |
| プロトコル追随 | 不要 | MCP バージョンアップ対応 |
| 動的クエリ | ✗（静的ファイル） | ✓ |
| 十分か？ | API シグネチャの参照には十分 | 動的な検索・フィルタが必要な場合 |

**トレードオフ**: context7local は静的なスナップショット。リアルタイムの動的検索やフィルタリングが必要な場合は MCP サーバーが適している。しかし「AI にライブラリの API を教える」という目的には、静的ファイルで十分。

## まとめ

AI コーディングアシスタントに社内ライブラリを教える問題は、MCP サーバーを建てるまでもなく解決できる。

1. `grep` で公開 API を抽出
2. マークダウンファイルに書き出し
3. AI が読める場所に配置

**複雑なインフラを作る前に、`grep` で十分かを考えよう。**

---

*context7local は Apache License 2.0 で公開されています。*
*GitHub: https://github.com/jasagiri/claude-skill-context7local*
