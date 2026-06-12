# Thinker — Releases

Compiled releases of **Thinker**, an autonomous multi-agent system that
discovers research problems, writes academic papers, and iteratively evolves
trading algorithms — driven by Claude.

This repository hosts the installers and prebuilt binaries. The application
is closed-source; binaries are published here as GitHub Releases.

## Install

**macOS / Linux**

```bash
curl -fsSL https://raw.githubusercontent.com/DogukanGun/thinker-releases/main/install.sh | bash
```

**Windows (PowerShell)**

```powershell
irm https://raw.githubusercontent.com/DogukanGun/thinker-releases/main/install.ps1 | iex
```

Then:

```bash
thinker            # first run opens the setup wizard, then an interactive run menu
thinker --help     # all flags
```

## Requirements

- The [Claude Code CLI](https://claude.com/claude-code), logged in (`claude login`) — Thinker drives Claude as its agent.
- **Optional:** Node.js — only for deploying your generated blog to Vercel.
- **Optional:** Docker — only for trading mode (Kafka error bus): `docker compose up -d kafka` inside `~/.thinker`.

## What you get

- `thinker` — the CLI. Run with no arguments for an interactive menu (modes: **research**, **topic**, **trading**).
- `thinker --server` — the monitoring dashboard + API at http://localhost:8585 (start runs from the browser, watch each pipeline phase live).
- Everything lives in `~/.thinker/` (config, outputs, papers, blog).

## Platforms

| Artifact | Platform |
|---|---|
| `thinker-<ver>-darwin-arm64.tar.gz` | macOS Apple Silicon |
| `thinker-<ver>-darwin-x86_64.tar.gz` | macOS Intel |
| `thinker-<ver>-linux-x86_64.tar.gz` | Linux x86_64 |
| `thinker-<ver>-windows-x64.zip` | Windows x64 |

macOS binaries are not yet notarized; the installer clears the quarantine
attribute. If Gatekeeper still complains: `xattr -dr com.apple.quarantine ~/.thinker/bin`.

## Update / uninstall

Re-run the install one-liner to update (config and outputs are preserved).

```bash
curl -fsSL https://raw.githubusercontent.com/DogukanGun/thinker-releases/main/install.sh | bash -s -- --uninstall
```
