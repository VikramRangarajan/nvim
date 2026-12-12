# nvimcfg

My Neovim config, plus `download.sh`, which installs everything it needs on a
fresh server **without sudo** — binaries go to `~/.local/bin`, Neovim itself to
`~/.local/opt`, and nothing touches a system package manager.

## Install

```sh
git clone git@github.com:VikramRangarajan/nvim.git ~/.config/nvim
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
| tree-sitter CLI | `v0.27.2`, or `v0.25.10` when glibc < 2.39 | 0.26+ prebuilt binaries need glibc 2.39; 0.25.10 needs 2.34 and still drives nvim-treesitter |

To bump Neovim, change `NVIM_VERSION`, then check the config still starts
cleanly before committing:

```sh
nvim --headless -c 'qa' && echo ok
```

## Local helpers

`bin/rv-recv` is the receiver that lets Neovim on a remote host push a file back
over the SSH connection (`<leader>rd` in the tree, `:RemoteOpen` elsewhere).
It runs on the machine you sit at, not on the server:

```sh
ln -sf ~/.config/nvim/bin/rv-recv ~/.local/bin/rv-recv
```

Requires one line in `~/.ssh/config` (the receiver is started by `LocalCommand`):

```
Host * !github.com
    RemoteForward 9400 127.0.0.1:9400
    PermitLocalCommand yes
    LocalCommand ~/.local/bin/rv-recv --ensure
```

Files arrive in `~/.cache/rv/<host>/<path>`. Diagnose with `:RemoteDoctor`.

`terminfo/xterm-ghostty.src` is Ghostty's terminal description, installed on
servers by `download.sh` so `TERM=xterm-ghostty` works over SSH.

## Requirements

- `curl` **or** `wget` — the script uses whichever is present (Alpine's busybox
  wget and RHEL's curl both work). It stops with a clear message if it has
  neither.
- A C compiler (`cc`/`gcc`/`clang`) to build treesitter parsers. Everything
  else is a prebuilt static binary. Without a compiler Neovim still starts and
  falls back to plain syntax highlighting.
- glibc >= 2.34 for the official Neovim builds. `download.sh` checks this and
  says so rather than leaving you with a segfault-ish error.
