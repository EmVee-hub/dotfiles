# dotfiles

This repository manages shell settings, user commands, and the Neovim
configuration. Neovim is tracked as the `nvim-conf` submodule and `setup.sh`
links its `init.lua` and `lua/` files into `~/.config/nvim`.

`setup.sh` installs the pinned `yaml-language-server` npm package without
Docker and links it into `~/.local/bin`.

`setup.sh` includes `gitconfig` from the user's global Git configuration,
preserving other user-specific Git settings while managing the shared defaults.

`setup.sh` links the tmux configuration to `~/.tmux.conf`. It enables tmux
clipboard integration so terminal applications such as GitHub Copilot CLI can
copy through OSC 52 to the terminal clipboard without mounting Windows drives.

Run `nvim-copilot [directory]` to open a tmux session with Neovim on the left
and `gh copilot` on the right. The directory defaults to the current directory.

## Production guard

`zsh/prod-guard.zsh` (sourced by `shell/zshrc`) shows the active kube context and
AWS profile at the start of the prompt, in bold red when the name matches
`PROD_PATTERN` (a case-insensitive regex, default `prod|prd|live`). Before a
mutating `kubectl`, `helm`, or `aws` command runs against a matching target, it
asks you to type the target's name. It honours `--context`, `--kube-context`,
`--kubeconfig`, `--profile`, `KUBECONFIG`, and `AWS_PROFILE`.

Set `PROD_PATTERN` and other employer-specific settings in `~/.zshrc.local`,
which `zshrc` sources last and which is not part of this public repository:

    PROD_PATTERN='^(acme-prod|eks-prod-.*)$'

Bypass a single command with `command kubectl ...`, or a whole shell with
`PROD_GUARD=off`. This guards against mistakes in interactive shells only;
scripts and coding agents that run commands non-interactively do not load it.
