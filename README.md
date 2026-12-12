# dotfiles

This repository manages shell settings, user commands, and the Neovim
configuration. Neovim is tracked as the `nvim-conf` submodule and `setup.sh`
links its `init.lua` and `lua/` files into `~/.config/nvim`.

`setup.sh` installs the pinned `yaml-language-server` npm package without
Docker and links it into `~/.local/bin`.

`setup.sh` includes `gitconfig` from the user's global Git configuration,
preserving other user-specific Git settings while managing the shared defaults.

`setup.sh` links each file in `shell/` to `~/.<name>` and each file in `bin/`
into `~/.local/bin`, and removes links it made earlier for files that no longer
exist here. Clipboard, browser and Windows program integration is left to WSL.

Run `nvim-copilot [directory]` to open a tmux session with Neovim on the left
and `gh copilot` on the right. The directory defaults to the current directory.
