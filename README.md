# claude-skill-context7local

[![Claude Code](https://img.shields.io/badge/Claude_Code-Skill-green)](https://claude.com/claude-code)
[![License](https://img.shields.io/badge/License-Apache_2.0-blue.svg)](LICENSE)

Local API reference generator for AI coding assistants (Claude Code Skill).

Extract public API signatures from your local projects and make them instantly accessible to Claude Code — without any server, MCP protocol, or cloud dependency.

## Problem

AI coding assistants like Claude Code can't see your internal library APIs. When working across multiple projects, they don't know that `interpretation-graph` exports `proc addNode*()` or that `nim-schema` provides `proc validate*()`. This leads to:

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
#    /context7local interpretation-graph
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
| Nim | `*.nimble` | `proc*/func*/type*` (exported symbols) |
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

### `list`

List all synced projects with language and description.

```bash
context7local list
# interpretation-graph          (nim)        Paraconsistent logic library
# my-web-app                    (typescript) React dashboard
```

### `get`

Show the full API reference for a project.

```bash
context7local get interpretation-graph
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
2. **Extract**: Uses `grep` to pull public API signatures (no AST parsing needed)
3. **Write**: Generates one markdown file per project in `~/.context7/`
4. **Read**: AI assistants read these files naturally via their file reading tools

No parsing libraries, no language servers, no network calls. Just `grep` and `find`.

## Comparison with Alternatives

| Feature | context7local | Context7 SaaS | MCP Server | Manual docs |
|---------|--------------|---------------|------------|-------------|
| Private/internal libs | ✓ | ✗ | ✓ | ✓ |
| Zero infrastructure | ✓ | ✓ | ✗ | ✓ |
| Auto-updated | ✓ (cron) | ✓ | ✓ | ✗ |
| Multi-language | ✓ | ✓ | varies | ✓ |
| Setup time | 1 min | 0 | 30+ min | ongoing |
| Dependencies | bash, grep | npm | varies | human |

## License

Apache License 2.0
