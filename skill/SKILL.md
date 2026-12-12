---
name: context7local
description: "Look up internal/private library APIs from ~/.context7/ local index. TRIGGER when: user references an internal library, needs API signatures for a dependency, or asks about available functions in a local package. Use for private libs that Context7 SaaS doesn't cover."
argument-hint: "<library-name> [search-query]"
last-reviewed: 2026-12-13
---

# Context7 Local — Internal Library API Lookup

ローカルに同期された内部ライブラリの API リファレンスを検索・表示する。
`~/.context7/` に `context7local sync` で生成されたドキュメントを参照する。

対象: $ARGUMENTS

---

## Phase 1: 引数解析

`$ARGUMENTS` から以下を解析:
- ライブラリ名（必須）: 最初の引数
- 検索クエリ（オプション）: 2番目以降の引数

---

## Phase 2: API リファレンス取得

### 2.1 ライブラリ指定あり

`~/.context7/<library-name>.md` を Read で読み込む。

ファイルが存在しない場合:
1. `~/.context7/` 内を Glob で検索し、部分一致するファイルを提示
2. 見つからなければ同期を提案: `! context7local sync --source-dir <path>`

### 2.2 検索クエリあり

Grep で `~/.context7/` 内を横断検索:
- パターン: `$ARGUMENTS` の検索クエリ
- path: `~/.context7/`
- 結果からプロジェクト名・ファイル名・シグネチャを表示

### 2.3 引数なし

`~/.context7/` 内のファイル一覧を Glob で取得し、利用可能なライブラリを表示。

---

## Phase 3: 結果表示

- API シグネチャを関数名・型名でグルーピングして表示
- ユーザーの質問に関連する部分をハイライト
- ドキュメントが大きい場合は関連部分のみ抽出

---

## 同期が古い場合

`Updated:` は、その API が最後に書き直された日で、最後に確かめた時刻は `~/.context7/.last-sync` (epoch 秒)。
変わったファイルの無いパッケージは書き直さないので、`Updated:` が古いだけでは古いと言えない。
`.last-sync` が 1 日以上前なら同期する: `context7local sync --source-dir <path>` (変わったものだけ読む)。

索引は手元のファイルから作る。作業コピーが main より古ければ、索引も古い。`Source:` の行が読んだ場所を示す。

---

## API が変わったとき

1. `context7local changes --for .` — このプロジェクトが依存するパッケージのうち、最近 7 日で API が消えた・変わったもの
2. `context7local changes <package>` — 消えた宣言 (`-`) と増えた宣言 (`+`)
3. `-` の名前を使っている所を検索し、新しい宣言に合わせて直す。直した後にビルドと試験を流す

消えたパッケージの最後の索引は `~/.context7/.stale/` にある。

---

## Context7 SaaS との使い分け

- **公開ライブラリ** (npm, PyPI, crates.io 等): `/context7 <library> <query>` を使う
- **内部/プライベートライブラリ**: `/context7local <library> [query]` を使う（このスキル）
