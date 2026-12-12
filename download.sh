# curl first; wget is a fallback (busybox wget differs, curl is not everywhere).
download() { # <url> <output-file>
    if command -v curl >/dev/null 2>&1; then
        curl -fsSL "$1" -o "$2"
    elif command -v wget >/dev/null 2>&1; then
        wget -q "$1" -O "$2"
    else
        echo "Need curl or wget to download $1" >&2
        exit 1
    fi
}

fetch() { # <url>  -> stdout, for piping into sh
    if command -v curl >/dev/null 2>&1; then
        curl -fsSL "$1"
    elif command -v wget >/dev/null 2>&1; then
        wget -qO- "$1"
    else
        echo "Need curl or wget to download $1" >&2
        exit 1
    fi
}

mkdir -p ~/.local/bin

# Install uv
fetch https://astral.sh/uv/install.sh | sh

# Install neovim (pinned; tarball, since AppImages need FUSE)
NVIM_VERSION=v0.13.0
NVIM_URL="https://github.com/neovim/neovim/releases/download/${NVIM_VERSION}/nvim-linux-x86_64.tar.gz"
mkdir -p ~/.local/opt
download "$NVIM_URL" nvim.tar.gz
rm -rf ~/.local/opt/nvim-${NVIM_VERSION}
tar -xzf nvim.tar.gz -C ~/.local/opt
mv ~/.local/opt/nvim-linux-x86_64 ~/.local/opt/nvim-${NVIM_VERSION}
ln -sf ~/.local/opt/nvim-${NVIM_VERSION}/bin/nvim ~/.local/bin/nvim
rm nvim.tar.gz

# Official builds need glibc >= 2.34
if ! ~/.local/bin/nvim --version >/dev/null 2>&1; then
    echo "nvim ${NVIM_VERSION} cannot run on this system (needs glibc >= 2.34)."
    echo "Pin an older NVIM_VERSION or build from source."
fi

# Install Ghostty's terminfo so TERM=xterm-ghostty works on this host (no sudo)
script_dir=$(cd -- "$(dirname -- "$0")" && pwd)
if command -v tic >/dev/null 2>&1 && [ -f "$script_dir/terminfo/xterm-ghostty.src" ]; then
    tic -x -o "$HOME/.terminfo" "$script_dir/terminfo/xterm-ghostty.src" 2>/dev/null \
        && echo "installed xterm-ghostty terminfo"
fi

# Install lazygit
download https://github.com/jesseduffield/lazygit/releases/download/v0.59.0/lazygit_0.59.0_linux_x86_64.tar.gz lazygit.tar.gz
mkdir -p lazygit_stuff
tar -xzf lazygit.tar.gz -C lazygit_stuff
mv lazygit_stuff/lazygit ~/.local/bin
rm -r lazygit*

# Install ruff
uv tool install ruff

# Install ripgrep
download https://github.com/BurntSushi/ripgrep/releases/download/15.1.0/ripgrep-15.1.0-x86_64-unknown-linux-musl.tar.gz ripgrep.tar.gz
mkdir -p ripgrep_stuff
tar -xzf ripgrep.tar.gz -C ripgrep_stuff/
mv ripgrep_stuff/ripgrep-15.1.0-x86_64-unknown-linux-musl/rg ~/.local/bin
rm -r ripgrep*

# Install tree-sitter CLI (nvim-treesitter builds parsers with it).
case "$(uname -m)" in
    x86_64|amd64) TS_ARCH=x64 ;;
    aarch64|arm64) TS_ARCH=arm64 ;;
    *) echo "Unsupported architecture: $(uname -m)"; exit 1 ;;
esac

# 0.26+ prebuilt binaries need glibc >= 2.39; older distros (RHEL 9, Ubuntu
# 22.04) get 0.25.10 instead, which needs 2.34 and still drives nvim-treesitter.
glibc_minor=$(ldd --version 2>/dev/null | head -1 | grep -oE '[0-9]+\.[0-9]+$' | cut -d. -f2)
if [ -z "${glibc_minor:-}" ] || [ "$glibc_minor" -lt 39 ]; then
    TS_VERSION=v0.25.10
    download "https://github.com/tree-sitter/tree-sitter/releases/download/${TS_VERSION}/tree-sitter-linux-${TS_ARCH}.gz" tree-sitter.gz
    gunzip -c tree-sitter.gz >~/.local/bin/tree-sitter
    rm -f tree-sitter.gz
else
    TS_VERSION=v0.27.2
    download "https://github.com/tree-sitter/tree-sitter/releases/download/${TS_VERSION}/tree-sitter-cli-linux-${TS_ARCH}.zip" tree-sitter-cli.zip
    mkdir -p tree-sitter_stuff
    if command -v unzip >/dev/null 2>&1; then
        unzip -oq tree-sitter-cli.zip -d tree-sitter_stuff
    elif command -v python3 >/dev/null 2>&1; then
        python3 -m zipfile -e tree-sitter-cli.zip tree-sitter_stuff
    else
        tar -xf tree-sitter-cli.zip -C tree-sitter_stuff
    fi
    mv tree-sitter_stuff/tree-sitter ~/.local/bin
    rm -rf tree-sitter-cli.zip tree-sitter_stuff
fi
chmod u+x ~/.local/bin/tree-sitter

if ! ~/.local/bin/tree-sitter --version >/dev/null 2>&1; then
    echo "tree-sitter ${TS_VERSION} cannot run on this system (glibc too old, or musl)."
fi

# Install plugins, then parsers (parsers need a C compiler)
export PATH="$HOME/.local/bin:$PATH"
nvim --headless "+Lazy! sync" +qa

if ~/.local/bin/tree-sitter --version >/dev/null 2>&1 && { command -v cc >/dev/null 2>&1 || command -v gcc >/dev/null 2>&1 || command -v clang >/dev/null 2>&1; }; then
    nvim --headless -c "lua require('nvim-treesitter').install({'lua','vim','vimdoc','c','query','python','javascript'}):wait(600000)" +qa
else
    echo "Skipping treesitter parsers (need a working tree-sitter CLI + C compiler)."
    echo "Neovim still works; it falls back to plain syntax highlighting."
fi

# Install formatters (mason's ensure_installed only covers LSP servers).
# prettier needs node/npm, so install it separately: :MasonInstall prettier
cat > /tmp/mason-formatters.lua <<'LUA'
local registry = require("mason-registry")
registry.refresh()

local wanted = { "stylua", "clang-format", "tex-fmt" }
local handles = {}
for _, name in ipairs(wanted) do
    local ok, pkg = pcall(registry.get_package, name)
    if not ok then
        io.write(("[mason] unknown package: %s\n"):format(name))
    elseif not pkg:is_installed() then
        io.write(("[mason] installing %s\n"):format(name))
        table.insert(handles, pkg:install())
    end
end

if #handles == 0 then
    io.write("[mason] formatters already installed\n")
else
    -- Wait on the handles: is_installed() flips before they close, and exiting
    -- in that window makes mason abort the install.
    local finished = vim.wait(600000, function()
        for _, h in ipairs(handles) do
            if not h:is_closed() then
                return false
            end
        end
        return true
    end, 500)
    io.write(finished and "[mason] formatter installs finished\n" or "[mason] formatter install timed out\n")
end
LUA
nvim --headless -c "luafile /tmp/mason-formatters.lua" -c 'qa'
rm -f /tmp/mason-formatters.lua
