# nvimcfg

My Neovim config, plus `download.sh`, which installs everything it needs on a
fresh server **without sudo** — binaries go to `~/.local/bin`, Neovim itself to
`~/.local/opt`, and nothing touches a system package manager.

## Install

```sh
git clone git@github.com:VikramRangarajan/nvimcfg.git ~/.config/nvim
cd ~/.config/nvim
bash download.sh
```

`download.sh` installs uv, Neovim (pinned), lazygit, ripgrep, ruff, the
tree-sitter CLI, the treesitter parsers, and the formatters conform runs on save
(`stylua`, `clang-format`, `tex-fmt`).

## Pinned versions

Both are pinned in `download.sh` on purpose — floating versions have broken
this setup before.

| Tool | Pin | Why |
| --- | --- | --- |
| Neovim | `v0.13.0` (`NVIM_VERSION`) | `nightly` silently moved from 0.12-dev to 0.14-dev |
| tree-sitter CLI | `v0.27.2` (`TS_VERSION`) | the rewritten nvim-treesitter needs >= 0.26.1 |

To bump Neovim, change `NVIM_VERSION`, then check the config still starts
cleanly before committing:

```sh
nvim --headless -c 'qa' && echo ok
```

## Requirements

- `curl` **or** `wget` — the script uses whichever is present (Alpine's busybox
  wget and RHEL's curl both work). It stops with a clear message if it has
  neither.
- A C compiler (`cc`/`gcc`/`clang`) to build treesitter parsers. Everything
  else is a prebuilt static binary. Without a compiler Neovim still starts and
  falls back to plain syntax highlighting.
- glibc >= 2.34 for the official Neovim builds. `download.sh` checks this and
  says so rather than leaving you with a segfault-ish error.
