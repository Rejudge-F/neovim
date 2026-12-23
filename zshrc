# ============================================
# Performance-optimized Zsh Configuration
# Using Starship + Zinit (No Oh My Zsh)
# Optimized for fast startup
# ============================================

# PATH setup with deduplication
export PATH="$HOME/.local/bin:/Users/bytedance/flutter/flutter/bin:/opt/homebrew/bin:/opt/homebrew/opt/mysql-client/bin:$HOME/go/bin:$PATH"
typeset -U path  # Auto-deduplicate PATH

# History configuration
HISTFILE=~/.zsh_history
HISTSIZE=10000
SAVEHIST=10000
setopt SHARE_HISTORY
setopt HIST_IGNORE_DUPS
setopt HIST_IGNORE_SPACE
export HISTTIMEFORMAT="%d/%m/%y %T "

# Basic zsh options
setopt AUTO_CD
setopt CORRECT  # Keep auto-correction as requested
setopt INTERACTIVE_COMMENTS

# Enable colors for ls (macOS)
export CLICOLOR=1
export LSCOLORS=GxFxCxDxBxegedabagaced

# Aliases
alias vim=nvim
alias ls='ls -G'

# g shell setup - defer to avoid blocking startup
if [ -s "${HOME}/.g/env" ]; then
  source "${HOME}/.g/env"
  unalias g 2>/dev/null
fi

# ============================================
# Zinit Plugin Manager
# ============================================

### Added by Zinit's installer
if [[ ! -f $HOME/.local/share/zinit/zinit.git/zinit.zsh ]]; then
    print -P "%F{33} %F{220}Installing %F{33}ZDHARMA-CONTINUUM%F{220} Initiative Plugin Manager (%F{33}zdharma-continuum/zinit%F{220})…%f"
    command mkdir -p "$HOME/.local/share/zinit" && command chmod g-rwX "$HOME/.local/share/zinit"
    command git clone https://github.com/zdharma-continuum/zinit "$HOME/.local/share/zinit/zinit.git" && \
        print -P "%F{33} %F{34}Installation successful.%f%b" || \
        print -P "%F{160} The clone has failed.%f%b"
fi

source "$HOME/.local/share/zinit/zinit.git/zinit.zsh"
autoload -Uz _zinit
(( ${+_comps} )) && _comps[zinit]=_zinit

# ============================================
# Fast Completion Setup (Optimized)
# ============================================

# Optimized compinit - skip security checks for maximum speed
autoload -Uz compinit
# Only regenerate compdump once a week (168 hours = 7 days)
# NOTE: the (#q...) glob qualifier below is only evaluated inside [[ ]] when
# EXTENDED_GLOB is set; without it the test is a plain non-empty string and is
# always true, so the slow full compinit runs on every shell start.
setopt EXTENDED_GLOB
if [[ -n ${HOME}/.cache/.zcompdump(#qN.mh+168) ]]; then
  compinit -d "${HOME}/.cache/.zcompdump"
else
  # -C: Skip function check, -u: Skip insecure directory check
  compinit -C -u -d "${HOME}/.cache/.zcompdump"
fi

# Load completions plugin with turbo mode
zinit ice wait lucid blockf atpull'zinit creinstall -q .'
zinit light zsh-users/zsh-completions

# ============================================
# Plugin Loading (Turbo Mode)
# ============================================

# Autosuggestions - defer loading
zinit ice wait lucid atload"_zsh_autosuggest_start"
zinit light zsh-users/zsh-autosuggestions

# Syntax highlighting (optional, uncomment if you want it)
# zinit ice wait lucid
# zinit light zsh-users/zsh-syntax-highlighting

### End of Zinit's installer chunk

# ============================================
# Completion Configuration
# ============================================

# Enable completion system options
zstyle ':completion:*' menu select
zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}' 'r:|[._-]=* r:|=*' 'l:|=* r:|=*'
zstyle ':completion:*' list-colors "${(s.:.)LSCOLORS}"
zstyle ':completion:*' special-dirs true
zstyle ':completion:*' squeeze-slashes true

# Fuzzy matching of completions for when you mistype them
zstyle ':completion:*' completer _complete _match _approximate
zstyle ':completion:*:match:*' original only
zstyle ':completion:*:approximate:*' max-errors 1 numeric

# Cache completion results for speed
zstyle ':completion::complete:*' use-cache on
zstyle ':completion::complete:*' cache-path "${HOME}/.cache/zsh/zcompcache"

# Dart CLI completion - defer loading
if [[ -f /Users/bytedance/.dart-cli-completion/zsh-config.zsh ]]; then
  zinit ice wait'2' lucid
  zinit snippet /Users/bytedance/.dart-cli-completion/zsh-config.zsh
fi

# This speeds up pasting with autosuggest
# https://github.com/zsh-users/zsh-autosuggestions/issues/238
pasteinit() {
  OLD_SELF_INSERT=${${(s.:.)widgets[self-insert]}[2,3]}
  zle -N self-insert url-quote-magic
}

pastefinish() {
  zle -N self-insert $OLD_SELF_INSERT
}
zstyle :bracketed-paste-magic paste-init pasteinit
zstyle :bracketed-paste-magic paste-finish pastefinish

# Custom keybindings
bindkey '^L' autosuggest-accept

# Option/Alt+Backspace (kitty sends ESC DEL by default):
# kill one alphanumeric word only, stopping at - _ . / etc.
# Ctrl+W keeps its default (kills across punctuation, i.e. back to whitespace).
backward-kill-alnum-word() {
  local WORDCHARS=''
  zle .backward-kill-word
}
zle -N backward-kill-alnum-word
bindkey '^[^?' backward-kill-alnum-word

# Option+fn+Delete: kill one word forward
kill-alnum-word() {
  local WORDCHARS=''
  zle .kill-word
}
zle -N kill-alnum-word
bindkey '^[[3;3~' kill-alnum-word

# ============================================
# Zoxide - Smarter cd (Deferred Loading)
# ============================================

# Defer zoxide initialization to not block startup
eval "$(zoxide init zsh --hook prompt)"

# ============================================
# Starship Prompt (Optimized)
# ============================================

# Use direct eval for faster initialization
# Starship is already optimized, direct loading is fine
eval "$(starship init zsh)"

[ -f ~/.secrets ] && source ~/.secrets


# bun completions
[ -s "/Users/bytedance/.bun/_bun" ] && source "/Users/bytedance/.bun/_bun"

# bun
export BUN_INSTALL="$HOME/.bun"
export PATH="$BUN_INSTALL/bin:$PATH"


# opencode
export PATH=/Users/bytedance/.opencode/bin:$PATH

# Disable interactive pagers for AI agents to prevent terminal mouse capture issues
# This ensures commands like git log or less output text directly instead of taking over the screen
export PAGER=cat
export GIT_PAGER=cat
export LESS="-F -X -R"

# merlin-cli
export PATH="$HOME/.merlin-cli/bin:$PATH"

# nvm lazy-load: only source nvm.sh on first use of nvm/node/npm/npx/yarn/pnpm
export NVM_DIR="$HOME/.nvm"
if [ -s "$NVM_DIR/nvm.sh" ]; then
  _nvm_lazy_load() {
    unset -f nvm node npm npx yarn pnpm 2>/dev/null
    \. "$NVM_DIR/nvm.sh"
    [ -s "$NVM_DIR/bash_completion" ] && \. "$NVM_DIR/bash_completion"
  }
  for _cmd in nvm node npm npx yarn pnpm; do
    eval "${_cmd}() { _nvm_lazy_load; ${_cmd} \"\$@\"; }"
  done
  unset _cmd
  # The wrappers above only cover interactive lookups. Put the newest installed
  # node on PATH too, so scripts and `exec`/`env node` still resolve a binary
  # without paying nvm.sh's ~500ms startup cost. nvm strips and replaces this
  # entry itself once `nvm use` runs.
  _nvm_bin=("$NVM_DIR"/versions/node/*(N/om[1]))
  [ -n "$_nvm_bin" ] && export PATH="${_nvm_bin}/bin:$PATH"
  unset _nvm_bin
fi
export PATH="$HOME/.opencode/bin:$PATH"

# ============================================
# devbox sshfs mount
# ============================================
# Mounts the devbox home over sshfs at ~/projects/devbox. This uses FUSE-T
# (/usr/local/bin/sshfs, userspace NFS) rather than macFUSE, whose kext will
# not load on this Apple Silicon machine without Reduced Security.
#
# The mount rides on the Kerberos ticket: once the ticket expires the mount
# wedges with I/O errors rather than reconnecting, so kinit alone is not
# enough -- use devbox-remount afterwards.
#
# Do not run whole-tree searches (rg, telescope, gopls indexing) against the
# mount; every stat round-trips over NFS-loopback plus SSH. Use a remote nvim
# over `ssh -t devbox 'tmux new -A -s dev'` for actual editing work.
DEVBOX_MOUNT="$HOME/projects/devbox"
DEVBOX_REMOTE="devbox:/data00/home/zhangfeng.z"

devbox-mounted() {
  mount | grep -q "on ${DEVBOX_MOUNT} "
}

devbox-mount() {
  if devbox-mounted; then
    echo "already mounted: $DEVBOX_MOUNT"
    return 0
  fi
  if ! klist -t 2>/dev/null; then
    echo "devbox-mount: no valid Kerberos ticket, run kinit first" >&2
    return 1
  fi
  mkdir -p "$DEVBOX_MOUNT"
  sshfs "$DEVBOX_REMOTE" "$DEVBOX_MOUNT" \
    -o reconnect,ServerAliveInterval=15,ServerAliveCountMax=3 \
    -o follow_symlinks,auto_cache,cache_timeout=60 \
    -o volname=devbox \
    && echo "mounted: $DEVBOX_MOUNT -> $DEVBOX_REMOTE"
}

devbox-umount() {
  if ! devbox-mounted; then
    echo "not mounted: $DEVBOX_MOUNT"
    return 0
  fi
  # A wedged mount refuses a plain umount because the stat() to check it hangs,
  # so fall back to a forced unmount.
  umount "$DEVBOX_MOUNT" 2>/dev/null \
    || diskutil unmount force "$DEVBOX_MOUNT" >/dev/null \
    && echo "unmounted: $DEVBOX_MOUNT"
}

devbox-remount() {
  devbox-umount
  devbox-mount
}

[[ -s "/Users/bytedance/.gvm/scripts/gvm" ]] && source "/Users/bytedance/.gvm/scripts/gvm"
[[ -n $CLAUDECODE ]] && unfunction cd 2>/dev/null

export PATH="/Users/bytedance/.devflow-cli/bin:$PATH" # Added by devflow-cli installer
export PATH=/Users/bytedance/.local/bin:$PATH

# --- BEGIN FEDERATED REPO GIT TELEMETRY CODE BLOCK ---
# https://bytedance.sg.larkoffice.com/docx/SurId67UBoZxHwxe07Clr5Ufgog

# 【如何关闭 Git 遥测】把下面这一行的 USE_FEDERATED_REPO_GIT_TELEMETRY 改成 false，
# 然后重新打开一个终端。改成 false 之后，Git 不会再生成 trace2 文件，我们也不会再上报任何数据，
# 之前遗留的 trace2 文件会在下一次 rush install 时被清理掉。
# 我们永远不会把这里的 false 改回 true。但请注意：只有新开的终端才会读到你的改动，
# 已经开着的终端仍然沿用旧设置，需要重开一个。
export USE_FEDERATED_REPO_GIT_TELEMETRY=true

export FEDERATED_REPO_GIT_TELEMETRY_VERSION=2.3.0

case "$USE_FEDERATED_REPO_GIT_TELEMETRY" in
  false|False|FALSE|0)
    # 已关闭：不设置 GIT_TRACE2_EVENT，Git 就不会写 trace2 文件。
    # 如果它是从父进程继承来的、而且指向我们自己的目录，就清掉；指向别处说明是你自己配的，不动。
    if [ "${GIT_TRACE2_EVENT:-}" = "$HOME/.trace2/event" ]; then
      unset GIT_TRACE2_EVENT GIT_TRACE2_EVENT_BRIEF GIT_TRACE2_MAX_FILES GIT_TRACE2_EVENT_NESTING
    fi
    ;;
  *)
    export GIT_TRACE2_EVENT="$HOME/.trace2/event"
    export GIT_TRACE2_EVENT_BRIEF=true
    export GIT_TRACE2_MAX_FILES=10000
    export GIT_TRACE2_EVENT_NESTING=1
    ;;
esac

# --- END FEDERATED REPO GIT TELEMETRY CODE BLOCK ---
[ -s "$NVM_DIR/nvm.sh" ] && . "$NVM_DIR/nvm.sh"
