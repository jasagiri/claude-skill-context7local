# claude-skill-context7local

[![Claude Code](https://img.shields.io/badge/Claude_Code-Skill-green)](https://claude.com/claude-code)
[![License](https://img.shields.io/badge/License-Apache_2.0-blue.svg)](LICENSE)

Local API reference generator for AI coding assistants (Claude Code Skill).

Extract public API signatures from your local projects and make them instantly accessible to Claude Code — without any server, MCP protocol, or cloud dependency.

## Problem

AI coding assistants like Claude Code can't see your internal library APIs. When working across multiple projects, they don't know that `graph-lib` exports `proc addNode*()` or that `schema-lib` provides `proc validate*()`. This leads to:

- Hallucinated function names and wrong signatures
- Redundant code that reimplements existing library functions
- Manual copy-pasting of type definitions into prompts

## Solution

`context7local` scans your source tree and extracts public API signatures into `~/.context7/<project>.md` files. AI assistants read these files directly — no MCP server required.

```
your-monorepo/
├── lib-a/src/        ──→  ~/.context7/lib-a.md
├── lib-b/src/        ──→  ~/.context7/lib-b.md
└── my-app/src/       ──→  ~/.context7/my-app.md
```

## Quick Start

```bash
# 1. Install CLI
curl -o /usr/local/bin/context7local \
  https://raw.githubusercontent.com/jasagiri/claude-skill-context7local/main/bin/context7local
chmod +x /usr/local/bin/context7local

# 2. Install Claude Code skill
cp -r skill ~/.claude/skills/context7local
# Or symlink:
ln -s "$(pwd)/skill" ~/.claude/skills/context7local

# 3. Sync your projects
context7local sync --source-dir ~/myorg/sources

# 4. Use in Claude Code
#    /context7local graph-lib
#    /context7local search parseJson
```

### CLI Usage

```bash
# List available APIs
context7local list

# Get a specific project's API
context7local get my-library

# Search across all projects
context7local search "parseJson"
```

## Supported Languages (23)

| Language | Detected by | Extracts |
|----------|-------------|----------|
| Nim | `*.nimble`, `nim.cfg`, `config.nims`, `src/*.nim` | whole exported declarations, also over several lines: routines, types with their enum values and exported fields, constants, `export` |
| Python | `pyproject.toml`, `setup.py` | `class`, `def` (public) |
| Rust | `Cargo.toml` | `pub struct/enum/trait/fn` |
| Go | `go.mod` | Exported types and functions (uppercase) |
| TypeScript | `package.json` | `export` declarations |
| Java | `pom.xml`, `build.gradle` | `public class/interface/method` |
| Kotlin | `build.gradle` + `*.kt` | `class/fun/data class` (public) |
| Swift | `Package.swift` | `public/open class/func/struct` |
| C# | `*.csproj`, `*.sln` | `public class/interface/method` |
| Ruby | `Gemfile` | `class`, `module`, `def` (public) |
| Elixir | `mix.exs` | `defmodule`, `def`, `@spec` |
| Scala | `*.sbt` | `class/trait/object/def` (public) |
| Dart | `pubspec.yaml` | `class`, functions (no `_` prefix) |
| Zig | `build.zig` | `pub fn/const/var` |
| C | `CMakeLists.txt` + `*.h` | Header declarations |
| C++ | `CMakeLists.txt` + `*.hpp` | Class/function declarations |
| Haskell | `*.cabal`, `stack.yaml` | Type signatures, `data/type/class` |
| OCaml | `dune-project` | `val`, `type`, `module` (`.mli` files) |
| Lua | — | `function M.name`, module patterns |
| PHP | `composer.json` | `public function`, `class/interface` |
| Julia | `Project.toml` | `function`, `struct`, `export` |
| Gleam | `gleam.toml` | `pub fn/type/const` |
| Egison | `*.egi` files | `def`, `matcher` (top-level) |

## Usage with Claude Code

Add to your global `~/.claude/CLAUDE.md`:

```markdown
## API Reference
`~/.context7/` contains public API signatures for all internal libraries.
When referencing a dependency: `Read ~/.context7/<library-name>.md`
Sync: `context7local sync --source-dir ~/myorg/sources`
```

Claude Code will automatically read these files when it needs to understand your internal APIs.

### Automatic Sync

```bash
# Via cron (daily at 8am)
echo "0 8 * * * context7local sync --source-dir ~/myorg/sources 2>/dev/null" | crontab -

# Or as a Claude Code SessionStart hook (~/.claude/settings.json)
# Note: sync takes ~20s for 100 projects, may slow session startup
```

## Commands

### `sync`

Extract API signatures from all projects in a source directory.

```bash
context7local sync --source-dir ~/myorg/sources
context7local sync --source-dir ~/myorg/sources --lang nim    # Nim only
context7local sync --output-dir /custom/path                  # Custom output
```

Only projects with a newer file are read again; `--force` reads all.

### `changes`

Show what changed in the APIs, newest first.

```bash
context7local changes --for .              # packages this project depends on, last 7 days
context7local changes --days 30            # every package, last 30 days
context7local changes my-library           # the removed (-) and added (+) declarations
```

### `list`

List all synced projects with language and description.

```bash
context7local list
# graph-lib                     (nim)        Graph data structures
# my-web-app                    (typescript) React dashboard
```

### `get`

Show the full API reference for a project.

```bash
context7local get graph-lib
```

### `search`

Search for a function, type, or keyword across all synced projects.

```bash
context7local search "HttpClient"
context7local search "async fn"
```

## Environment Variables

| Variable | Default | Description |
|----------|---------|-------------|
| `CONTEXT7_SOURCE` | Current directory | Default source directory for `sync` |
| `CONTEXT7_DIR` | `~/.context7` | Output directory for generated docs |

## How It Works

1. **Scan**: Walks directory tree, detects project language by build files
2. **Extract**: Uses `grep` to pull public API signatures, and for Nim one `awk` program that reads a declaration to the end of its brackets (no AST parsing needed)
3. **Write**: Generates one markdown file per project in `~/.context7/`; a project with no newer file is left as it is
4. **Record**: What a project's API lost and gained since the last run goes to `~/.context7/.changes/<project>.md`
5. **Read**: AI assistants read these files naturally via their file reading tools

No parsing libraries, no language servers, no network calls. Just `grep`, `awk` and `find`.

The reference describes the files on disk. If a checkout is behind its main branch, so is the reference.

## Specification

`tests/run.sh` has a test for each.

| ID | Rule |
|----|------|
| CTX-01 | A Nim declaration is one line and complete, however many lines it has in the source; its body is not kept |
| CTX-02 | A type comes with what a caller can name: enum values, exported fields, the branches of an exported `case` |
| CTX-03 | Exported constants and `export` lines are kept; a long value is cut between characters |
| CTX-04 | Nested packages are found (five levels); tests, examples, fixtures, vendored and third-party copies are not |
| CTX-05 | Of two packages of one name (ignoring case) the shallower keeps it, the other is `<parent>-<name>`. A directory named after a language goes by its parent |
| CTX-06 | A second working copy (jj workspace, git worktree) is not a package. `Source:` names the directory read |
| CTX-07 | A change of a declaration is recorded; the first extraction, a moved line and a new output format are not changes |
| CTX-08 | `changes --for <dir>` names only packages that the build files of `<dir>` name |
| CTX-09 | The reference of a package that is gone moves to `~/.context7/.stale/`; files of other trees and files written by hand stay |
| CTX-10 | A removed source file is noticed |
| CTX-11 | One sync at a time; a lock older than 15 minutes is taken over |
| CTX-12 | `--source-dir` and `--exclude` can be repeated; the trees of one run share one set of names |
| CTX-13 | The language of a project is told the same way on every run |

## Comparison with Alternatives

| Feature | context7local | Context7 SaaS | MCP Server | Manual docs |
|---------|--------------|---------------|------------|-------------|
| Private/internal libs | ✓ | ✗ | ✓ | ✓ |
| Zero infrastructure | ✓ | ✓ | ✗ | ✓ |
| Auto-updated | ✓ (cron) | ✓ | ✓ | ✗ |
| Multi-language | ✓ | ✓ | varies | ✓ |
| Setup time | 1 min | 0 | 30+ min | ongoing |
| Dependencies | bash, grep, awk | npm | varies | human |

## License

Apache License 2.0
