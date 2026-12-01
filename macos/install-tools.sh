#!/usr/bin/env bash
# macOS client bootstrap. Homebrew CLI tools + user-wide AGENTS.md.
#
# What: brew bundle the sibling Brewfile, uv ruff/mypy/ty/sqlfluff/yamllint, prettier, install-agents.py.
# Run:  bash macos/install-tools.sh
#       bash macos/install-tools.sh --dry-run
#       bash macos/install-tools.sh --force
#       bash macos/install-tools.sh --update   (upgrade the verify toolchain in place;
#         language toolchains stay on their installed versions)
#
# Needs Homebrew. Does not edit zsh/bash profiles. Does not install Rancher
# Desktop or the WireGuard app (see macos/README.md). Mac is not a CUDA host.
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "$SCRIPT_DIR/.." && pwd)"
BREWFILE="$SCRIPT_DIR/Brewfile"
AGENTS_PY="$REPO_ROOT/dotfiles/install-agents.py"

DRY_RUN=0
FORCE=0
UPDATE=0

usage() {
    sed -n '2,10p' "$0" | sed 's/^# //;s/^#//'
}

parse_args() {
    while [ $# -gt 0 ]; do
        case "$1" in
        --dry-run) DRY_RUN=1 ;;
        --force) FORCE=1 ;;
        --update) UPDATE=1 ;;
        -h | --help)
            usage
            exit 0
            ;;
        *)
            echo "error: unknown arg $1" >&2
            usage >&2
            exit 1
            ;;
        esac
        shift
    done
}

need_darwin() {
    if [ "$(uname -s)" != "Darwin" ]; then
        echo "error: macOS only (uname is $(uname -s))" >&2
        exit 1
    fi
}

find_brew() {
    if command -v brew >/dev/null 2>&1; then
        return 0
    fi
    if [ -x /opt/homebrew/bin/brew ]; then
        eval "$(/opt/homebrew/bin/brew shellenv)"
        return 0
    fi
    if [ -x /usr/local/bin/brew ]; then
        eval "$(/usr/local/bin/brew shellenv)"
        return 0
    fi
    echo "error: Homebrew not found. Install from https://brew.sh" >&2
    exit 1
}

install_formulae() {
    echo "==> brew bundle ($BREWFILE)"
    if [ "$DRY_RUN" -eq 1 ]; then
        echo "    would brew bundle install --file $BREWFILE"
        grep '^brew ' "$BREWFILE" | sed 's/^/    /'
        return 0
    fi
    local args
    args=(--file "$BREWFILE")
    if [ "$FORCE" -eq 1 ]; then
        args+=(--force)
    fi
    brew bundle install "${args[@]}"
}

install_uv_tools() {
    echo "==> python tools (ruff, mypy, ty, sqlfluff, yamllint) via uv"
    if [ "$DRY_RUN" -eq 1 ]; then
        if [ "$UPDATE" -eq 1 ]; then
            echo "    would uv tool upgrade ruff mypy ty sqlfluff yamllint"
        else
            echo "    would uv tool install ruff mypy ty sqlfluff yamllint"
        fi
        return 0
    fi
    if ! command -v uv >/dev/null 2>&1; then
        echo "error: uv not on PATH after brew bundle" >&2
        exit 1
    fi
    if [ "$UPDATE" -eq 1 ]; then
        uv tool upgrade ruff mypy ty sqlfluff yamllint
    else
        uv tool install ruff
        uv tool install mypy
        uv tool install ty
        uv tool install sqlfluff
        uv tool install yamllint
    fi
    export PATH="$HOME/.local/bin:$PATH"
}

update_linters() {
    echo "==> upgrade linters/review tools (brew, installed ones only)"
    wanted="shellcheck shfmt hadolint ktlint taplo gitleaks osv-scanner git-delta ast-grep bun"
    # One formula per line; fold to spaces so the membership test below sees
    # every entry, not just a lone installed formula.
    have="$(brew list --formula 2>/dev/null | tr '\n' ' ')"
    upgrade=""
    for f in $wanted; do
        case " $have " in
        *" $f "*) upgrade="$upgrade $f" ;;
        esac
    done
    if [ -z "$upgrade" ]; then
        echo "    none of the linter formulae are installed -- skip"
        return 0
    fi
    if [ "$DRY_RUN" -eq 1 ]; then
        # Splitting $upgrade on purpose: it holds a word list of formulae.
        # shellcheck disable=SC2086
        echo "    would brew upgrade $upgrade"
        return 0
    fi
    # Splitting $upgrade on purpose: it holds a word list of formulae.
    # shellcheck disable=SC2086
    brew upgrade $upgrade
}

install_prettier() {
    echo "==> prettier (npm global)"
    if [ "$DRY_RUN" -eq 1 ]; then
        if [ "$UPDATE" -eq 1 ]; then
            echo "    would npm update -g prettier"
        else
            echo "    would npm install -g prettier"
        fi
        return 0
    fi
    if [ "$UPDATE" -eq 1 ] && command -v npm >/dev/null 2>&1; then
        npm update -g prettier
        return 0
    fi
    if command -v prettier >/dev/null 2>&1; then
        echo "    prettier already on PATH: $(command -v prettier)"
        return 0
    fi
    if ! command -v npm >/dev/null 2>&1; then
        echo "error: npm not on PATH after brew bundle" >&2
        exit 1
    fi
    npm install -g prettier
}

find_python() {
    if command -v python3 >/dev/null 2>&1; then
        echo python3
        return 0
    fi
    if command -v python >/dev/null 2>&1; then
        echo python
        return 0
    fi
    echo "error: python3 not on PATH after brew bundle" >&2
    exit 1
}

install_agents() {
    echo "==> user-wide AGENTS.md (OpenCode pointer)"
    local py args
    py="$(find_python)"
    args=("$AGENTS_PY")
    if [ "$DRY_RUN" -eq 1 ]; then
        args+=(--dry-run)
    fi
    if [ "$FORCE" -eq 1 ]; then
        args+=(--force)
    fi
    "$py" "${args[@]}"
}

install_git_hooks() {
    echo "==> repo git hooks (.githooks)"
    if [ "$DRY_RUN" -eq 1 ]; then
        echo "    would git -C $REPO_ROOT config core.hooksPath .githooks"
        return 0
    fi
    if [ ! -d "$REPO_ROOT/.githooks" ]; then
        echo "    skip: no .githooks dir in $REPO_ROOT"
        return 0
    fi
    if ! command -v git >/dev/null 2>&1; then
        echo "error: git not on PATH after brew bundle" >&2
        exit 1
    fi
    git -C "$REPO_ROOT" config core.hooksPath .githooks
    echo "    git hooks: core.hooksPath=.githooks"
}

print_next() {
    echo
    echo "Done. Open a new terminal so PATH picks up brew, uv, and rustup."
    echo "uv tools (ruff, mypy, ty, sqlfluff, yamllint):  export PATH=\"\$HOME/.local/bin:\$PATH\""
    echo "Java (keg-only):  export PATH=\"\$(brew --prefix openjdk@21)/bin:\$PATH\""
    echo "python alias:     export PATH=\"\$(brew --prefix python)/libexec/bin:\$PATH\""
    echo "WireGuard app:    brew install --cask wireguard   (or the App Store)"
    echo "  then import a peer conf from: python sites/vpn/deploy.py peer laptop"
    echo "  or: bash sites/vpn/clients/connect.sh laptop.conf"
    echo "Docker engine:    brew install --cask rancher     (not Docker Desktop)"
    echo "This Mac is a client. CUDA CAD/LLM stays on gpu-1 / cad-ws (sites/hosts)."
}

parse_args "$@"
need_darwin
find_brew
if [ "$UPDATE" -eq 1 ]; then
    update_linters
else
    install_formulae
fi
install_uv_tools
install_prettier
install_agents
install_git_hooks
print_next
