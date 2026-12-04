#!/opt/homebrew/bin/bash

# Non-package installations (add/update these first)
# filezilla
# google drive - don't use brew
# libre office settings
## download, install aptos fonts - https://www.microsoft.com/en-us/download/details.aspx?id=106087
## View -> User Interface -> Tabbed, all
## 3 Lines -> Options -> LibreOffice Writer -> Basic Fonts (Western), default aptos, heading aptos display
## 3 Lines -> Options -> LibreOffice Writer -> Compatibility, word-compatible..., use word-compatible..., default
## 3 Lines -> Options -> Load/Save -> General, always save as 365 and warn uncheck. Repeat for calc and impress.
## 3 Lines -> Options -> LibreOffice -> Advanced, uncheck java runtime.
# screen shot: In Finder locate Application/Utilities/ScreenShot.app, grab a hold of the app, and drag/drop onto the Dock.
# sudo git lfs install --system
# twg: bash <(curl -fsSL https://teamwork-graph.atlassian.com/cli/install)

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Check password before proceeding
if dscl /Search -authonly "$USERNAME" "$($SUDO_ASKPASS)"; then
    echo "Password is correct."
else
    echo "Password is incorrect."
    exit 1
fi

source "${script_dir}/../lib/sudo-askpass.sh"
source "${script_dir}/../lib/install-helpers.sh"

setup_brew_env

brew_bootstrap

# taps
brew_trust_tap deskflow/tap
brew_trust_tap powershell/tap
brew_trust_tap snyk/tap

log_section "formulae"

# formulae
brew_install_formula bash
brew_install_formula bat

# blesh
if [ ! -d ~/.local/share/blesh ] || [ "$(find ~/.local/share/blesh -maxdepth 0 -mtime +29)" ]; then
    cd ~ && curl -fsSL https://github.com/akinomyoga/ble.sh/releases/download/nightly/ble-nightly.tar.xz | tar xJf - && bash ble-nightly/ble.sh --install ~/.local/share && rm -rf ble-nightly && cd -
fi

brew_install_formula btop
brew_install_formula bun
brew_install_formula curl
brew_install_formula deskflow
brew_install_formula docker-compose
brew_install_formula fastfetch
brew_install_formula ffmpeg
brew_install_formula fzf
brew_install_formula gh
brew_install_formula gifsicle

brew_install_formula git
git config --global http.sslBackend openssl
git config --global maintenance.auto true
brew_install_formula git-lfs; git lfs install

brew_install_formula gradle
brew_install_formula granted
brew_install_formula helm
brew_install_formula jq
brew_install_formula libgit2
brew_install_formula libpq; brew link --force libpq
brew_install_formula lsd
brew_install_formula maven
brew_install_formula mermaid-cli
brew_install_formula nmap

# nvm and node
brew_install_formula nvm
nvm_install_lts_prune

brew_install_formula jandedobbeleer/oh-my-posh/oh-my-posh --formula; oh-my-posh disable notice
brew_install_formula perl
brew_install_formula pipx; pipx ensurepath
(brew_install_formula powershell; launchctl setenv POWERSHELL_UPDATECHECK Off) && brew link powershell
brew_install_formula pre-commit

if brew_install_formula python; then
    mapfile -t pipx_packages < <(pipx list --short | awk 'NF {print $1}')

    for package in "${pipx_packages[@]}"; do
        pipx uninstall "${package}"
    done

    pipx_reset_unattended
fi

brew_install_formula python@3.12
brew_install_formula ripgrep
brew_install_formula sbcl # steel bank common lisp
brew_install_formula snyk
brew_install_formula temurin --cask
brew_install_formula uv
brew_install_formula vim
brew_install_formula wget
brew_install_formula yarn
brew_install_formula zsh

log_section "casks"
refresh_sudo

# casks
brew_install_cask adobe-acrobat-reader
brew_install_cask alt-tab
brew_install_cask antigravity-cli
brew_install_cask bbedit
brew_install_cask claude
brew_install_cask dbeaver-community
brew_install_cask docker-desktop
brew_ensure_cask firefox
brew_install_cask gimp
brew_install_cask git-credential-manager
brew_install_cask github
brew_ensure_cask google-chrome
brew_ensure_cask google-chrome@beta
brew_install_cask gpg-suite
brew_ensure_cask grok-build
brew_install_cask hammerspoon
brew_install_cask hex-fiend
brew_install_cask iterm2
brew_install_cask itsycal
brew_install_cask krita
refresh_sudo
brew_install_cask libreoffice
brew_install_cask microsoft-auto-update
brew_ensure_cask microsoft-edge
brew_install_cask pgadmin4
brew_install_cask postgres-unofficial
brew_install_cask the-unarchiver
brew_ensure_cask visual-studio-code
brew_install_cask vlc
brew_install_cask wireshark-app

log_section "post-brew (npm/pipx/twg/copy/cleanup)"

# docker
docker info >/dev/null 2>&1 && docker pull crystaldba/postgres-mcp

# npm
npm config set fund false
npm install -g @pilatos/bitbucket-cli -q
npm install -g datadog-mcp-server -q

# pipx
pipx_ensure_inject busylight-for-humans uvicorn
pipx_ensure_package ipython
pipx_ensure_package openai-whisper

# teamwork graph (--output json suppresses progress lines and post-update tips)
twg update --output json

# zsh
git_clone_or_pull "https://github.com/zsh-users/zsh-autosuggestions" "${HOME}/.zsh/zsh-autosuggestions" --quiet
git_clone_or_pull "https://github.com/zsh-users/zsh-syntax-highlighting.git" "${HOME}/.zsh/zsh-syntax-highlighting" --quiet

source "${script_dir}/../lib/copy-config.sh"
source "${script_dir}/../lib/copy-projects-chad.sh"

# cleanup
brew_cleanup
