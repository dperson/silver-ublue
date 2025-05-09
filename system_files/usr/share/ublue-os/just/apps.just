# vim: set ft=make :

# alias for install-jetbrains-toolbox
[group('Apps')]
jetbrains-toolbox:
    @ujust install-jetbrains-toolbox

# Install JetBrains Toolbox | https://www.jetbrains.com/toolbox-app/
[group('Apps')]
install-jetbrains-toolbox:
    #!/usr/bin/env -S bash
    brew tap ublue-os/tap 2>/dev/null || true
    brew trust ublue-os/tap 2>/dev/null || true
    brew install --cask ublue-os/tap/jetbrains-toolbox-linux

# Install applications from curated Brewfiles
bbrew:
    #!/usr/bin/env -S bash
    if ! command -v bbrew &>/dev/null; then
      if gum confirm "Bold Brew is not installed, install it?" ; then
        set -e
        brew install bbrew
        set +e
      else
        exit 0
      fi
    fi
    echo "Note: Some of these take a while to load, we'll keep working on it."
    bbrew -f "/usr/share/ublue-os/homebrew/$(gum choose $(find \
          "/usr/share/ublue-os/homebrew"/*.Brewfile -exec basename '{}' \
          '.Brewfile' ';')).Brewfile"