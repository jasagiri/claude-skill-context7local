# Design

## Why files and not a server

An assistant that calls an internal library needs to read its signatures, nothing more. A documentation
server (for example over MCP) answers that too, but it has to be built, kept running and kept in step with
the protocol. Markdown files under `~/.context7/` need none of that: the assistant opens them with the file
tool it already has.

What this gives up: the files are a snapshot, so they are as old as the last `sync`.

## Why text tools and not a parser

Most languages mark a public declaration in the text: `pub`, `export`, `public`, a capital letter, a trailing
`*`. `grep` finds those marks in 23 languages from one script with nothing to install.

A line is not always a declaration, though. Nim signatures often span lines, and `grep` cut or missed them, so
Nim is read by one `awk` program that follows brackets and strings to the end of the declaration.

Not covered: what macros generate, and doc comments.

## Why changes are recorded

A snapshot does not say what moved. `sync` therefore compares each reference with the one before and keeps the
difference, without line numbers, so that moved code is not reported.
