#!/usr/bin/env bash
# =============================================================================
# RPT Workstation Setup Script — macOS (Apple Silicon)
# Run: chmod +x rpt-setup.sh && ./rpt-setup.sh
# =============================================================================

set -euo pipefail

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

info()    { echo -e "${GREEN}[INFO]${NC} $*"; }
warn()    { echo -e "${YELLOW}[WARN]${NC} $*"; }
error()   { echo -e "${RED}[ERROR]${NC} $*"; }
section() { echo -e "\n${GREEN}========== $* ==========${NC}"; }

# =============================================================================
# 0. Homebrew
# =============================================================================
section "Homebrew"
if ! command -v brew &>/dev/null; then
  info "Installing Homebrew..."
  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
  # Add brew to PATH for Apple Silicon
  echo 'eval "$(/opt/homebrew/bin/brew shellenv)"' >> "$HOME/.zprofile"
  eval "$(/opt/homebrew/bin/brew shellenv)"
else
  info "Homebrew already installed — updating..."
  brew update
fi

# =============================================================================
# 1. Core CLI tools
# =============================================================================
section "Core CLI Tools"

BREW_FORMULAE=(
  git
  gh           # GitHub CLI (gh plugin)
  vim
  direnv
  grc          # Generic colouriser (grc plugin)
  pre-commit
  keychain     # SSH keychain helper
  encode64     # base64 encode/decode util (coreutils covers this too)
  coreutils    # cp, etc.
  # Updated shell
  bash         # macOS ships bash 3.x — get current 5.x
  # Utilities
  tree         # directory tree viewer
  # Build toolchain (required by many formula & Python C extensions)
  autoconf
  m4
  gettext
  pkgconf      # modern pkg-config replacement
  # Crypto / TLS stack
  ca-certificates
  openssl@3
  libsodium
  libssh
  # Compression & runtime libs
  xz
  zstd
  lz4
  sqlite
  readline
  ncurses
  # YAML / Unicode / decimal runtime libs (pyenv Python builds need these)
  libyaml
  libunistring
  mpdecimal
)

for pkg in "${BREW_FORMULAE[@]}"; do
  if brew list --formula "$pkg" &>/dev/null; then
    info "Already installed: $pkg"
  else
    info "Installing: $pkg"
    brew install "$pkg" || warn "Failed to install $pkg — skipping"
  fi
done

# =============================================================================
# 2. Shells & ZSH enhancements
# =============================================================================
section "ZSH & Oh-My-Zsh"

if [ ! -d "$HOME/.oh-my-zsh" ]; then
  info "Installing Oh-My-Zsh..."
  RUNZSH=no CHSH=no sh -c \
    "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)"
else
  info "Oh-My-Zsh already installed"
fi

# zsh-interactive-cd & zsh-navigation-tools are bundled with OMZ — no extra install needed.
# Remind user to enable them in .zshrc plugins array.
warn "Remember to add these to your plugins=() in ~/.zshrc:"
warn "  git gh direnv docker-compose dotenv encode64 grc history"
warn "  golang node npm nvm pip pipenv pre-commit python rust"
warn "  ssh ssh-agent terraform vault vscode kubectl helm"
warn "  colored-man-pages zsh-interactive-cd zsh-navigation-tools"
warn "  ansible argocd aws azure flutter gcloud oc minikube istioctl"
warn "  nodenv pyenv virtualenv podman nanoc dotnet gradle vim-interaction yarn"

# =============================================================================
# 3. Languages & Version Managers
# =============================================================================
section "Languages & Version Managers"

# Node — via nvm (preferred) + nodenv as fallback
if ! command -v nvm &>/dev/null && [ ! -d "$HOME/.nvm" ]; then
  info "Installing nvm..."
  curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.39.7/install.sh | bash
else
  info "nvm already present"
fi

if ! brew list --formula nodenv &>/dev/null; then
  info "Installing nodenv..."
  brew install nodenv
fi

# Python — via pyenv
if ! brew list --formula pyenv &>/dev/null; then
  info "Installing pyenv..."
  brew install pyenv
fi

# Install specific Python versions used on personal machine
for py_ver in 3.13 3.14; do
  if pyenv versions --bare 2>/dev/null | grep -q "^${py_ver}"; then
    info "Python $py_ver already installed via pyenv"
  else
    info "Installing Python $py_ver via pyenv..."
    pyenv install "$py_ver" || warn "pyenv install $py_ver failed — run manually after setup"
  fi
done

# pyenv shell config — append to ~/.zshrc if not already present
ZSHRC="$HOME/.zshrc"
PYENV_INIT_BLOCK='
# pyenv — Python version management
export PYENV_ROOT="$HOME/.pyenv"
export PATH="$PYENV_ROOT/bin:$PATH"
eval "$(pyenv init -)"'

if grep -q 'pyenv init' "$ZSHRC" 2>/dev/null; then
  info "pyenv init already present in ~/.zshrc — skipping"
else
  info "Adding pyenv init block to ~/.zshrc..."
  echo "$PYENV_INIT_BLOCK" >> "$ZSHRC"
fi

# Python package managers
if ! brew list --formula pipenv &>/dev/null; then
  info "Installing pipenv..."
  brew install pipenv || warn "pipenv install failed"
else
  info "Already installed: pipenv"
fi

if ! command -v virtualenv &>/dev/null; then
  info "Installing virtualenv..."
  pip3 install --upgrade pip virtualenv 2>/dev/null || warn "pip/virtualenv upgrade failed"
else
  info "Already installed: virtualenv"
fi

# Python packages from personal machine
info "Installing Python packages (cffi, pycparser, certifi, cryptography)..."
pip3 install --upgrade cffi pycparser certifi cryptography 2>/dev/null \
  || warn "Some pip packages failed — run manually after setup"

# Timedog — macOS timing utility
if ! brew list --formula timedog &>/dev/null 2>/dev/null && ! command -v timedog &>/dev/null; then
  info "Installing timedog..."
  brew install nicowillis/homebrew-timedog/timedog 2>/dev/null \
    || warn "timedog not found in standard tap — install manually if needed"
fi

# Go
if ! brew list --formula go &>/dev/null; then
  info "Installing Go..."
  brew install go
fi

# Rust — via rustup
if ! command -v rustup &>/dev/null; then
  info "Installing Rust via rustup..."
  curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y
  source "$HOME/.cargo/env"
else
  info "Rust/rustup already installed"
fi

# .NET SDK
if ! command -v dotnet &>/dev/null; then
  info "Installing .NET SDK via Homebrew..."
  brew install --cask dotnet-sdk
else
  info ".NET already installed"
fi

# Flutter
if ! brew list --cask flutter &>/dev/null 2>/dev/null && ! command -v flutter &>/dev/null; then
  info "Installing Flutter..."
  brew install --cask flutter
else
  info "Flutter already installed"
fi

# Gradle
if ! brew list --formula gradle &>/dev/null; then
  info "Installing gradle..."
  brew install gradle || warn "gradle install failed"
else
  info "Already installed: gradle"
fi

# Yarn
if ! brew list --formula yarn &>/dev/null; then
  info "Installing yarn..."
  brew install yarn || warn "yarn install failed"
else
  info "Already installed: yarn"
fi

# =============================================================================
# 4. Cloud CLIs
# =============================================================================
section "Cloud CLIs"

# AWS CLI
if ! command -v aws &>/dev/null; then
  info "Installing AWS CLI..."
  brew install awscli
fi

# Azure CLI
if ! command -v az &>/dev/null; then
  info "Installing Azure CLI..."
  brew install azure-cli
fi

# Google Cloud SDK
if ! command -v gcloud &>/dev/null; then
  info "Installing Google Cloud SDK..."
  brew install --cask google-cloud-sdk
fi

# =============================================================================
# 5. HashiCorp Tools
# =============================================================================
section "HashiCorp Tools"

brew tap hashicorp/tap 2>/dev/null || true

for hashi_pkg in terraform vault; do
  if ! brew list --formula "hashicorp/tap/$hashi_pkg" &>/dev/null; then
    info "Installing $hashi_pkg..."
    brew install "hashicorp/tap/$hashi_pkg"
  else
    info "Already installed: $hashi_pkg"
  fi
done

# =============================================================================
# 6. Kubernetes & Container Tooling
# =============================================================================
section "Kubernetes & Containers"

K8S_TOOLS=(
  kubectl
  helm
  minikube
  argocd
  istioctl
  kind         # Kubernetes-in-Docker (local clusters)
  kustomize    # K8s config management
)

for tool in "${K8S_TOOLS[@]}"; do
  if ! command -v "$tool" &>/dev/null; then
    info "Installing $tool..."
    brew install "$tool" || warn "Failed to install $tool"
  else
    info "Already installed: $tool"
  fi
done

# OpenShift CLI (oc)
if ! command -v oc &>/dev/null; then
  info "Installing OpenShift CLI (oc)..."
  brew install openshift-cli
fi

# Podman (Docker-compatible daemonless runtime)
if ! command -v podman &>/dev/null; then
  info "Installing Podman..."
  brew install podman
fi

# docker-compose (standalone — also comes with Docker Desktop)
if ! command -v docker-compose &>/dev/null; then
  info "Installing docker-compose..."
  brew install docker-compose
fi

# =============================================================================
# 7. Configuration Management & IaC
# =============================================================================
section "Ansible"

if ! command -v ansible &>/dev/null; then
  info "Installing Ansible via pip..."
  pip3 install --user ansible || brew install ansible
else
  info "Ansible already installed"
fi

# =============================================================================
# 8. GUI Applications (Casks)
# =============================================================================
section "GUI Applications (Casks)"

CASKS=(
  visual-studio-code   # vscode plugin
)

for cask in "${CASKS[@]}"; do
  if brew list --cask "$cask" &>/dev/null; then
    info "Already installed (cask): $cask"
  else
    info "Installing cask: $cask"
    brew install --cask "$cask" || warn "Failed to install cask: $cask"
  fi
done

# =============================================================================
# 9. Misc / nanoc
# =============================================================================
section "Ruby & nanoc"

if ! command -v gem &>/dev/null; then
  warn "Ruby/gem not found — installing ruby via brew..."
  brew install ruby
fi

if ! gem list nanoc -i &>/dev/null 2>&1; then
  info "Installing nanoc..."
  gem install nanoc || warn "nanoc install failed (may need sudo or rbenv)"
fi

# =============================================================================
# 10. dotenv helper
# =============================================================================
section "dotenv"
# The OMZ dotenv plugin loads .env files automatically — no binary needed.
# Optionally install the standalone dotenv CLI:
# brew install dotenv-linter
info "OMZ dotenv plugin is source-only — no binary required."

# =============================================================================
# Done
# =============================================================================
section "Setup Complete"
info "Restart your terminal (or run: source ~/.zshrc) to apply all changes."
info "Don't forget to:"
echo "  1. Run 'nvm install --lts' to install a Node LTS version"
echo "  2. Run 'pyenv install 3.13' / 'pyenv install 3.14' if not auto-installed above"
echo "  3. Run 'pyenv global 3.13' to set your default Python"
echo "  4. Run 'rustup update' to keep Rust current"
echo "  5. Run 'gcloud init' to authenticate Google Cloud SDK"
echo "  6. Run 'aws configure' to set up AWS credentials"
echo "  7. Run 'az login' to authenticate Azure CLI"
echo "  8. Run 'vault login' with your Vault address configured"
echo "  9. Add 'export PATH=\"\$(brew --prefix)/opt/bash/bin:\$PATH\"' to ~/.zprofile to use brew bash"
echo " 10. Edit ~/.zshrc to enable all desired OMZ plugins (list printed above)"
