{ ... }:

# Replaces scripts/setup-dotfiles.sh for the config files and the zsh keybinding.
# Not covered: ~/.claude/settings.json (it also holds per-machine things, so it is still merged by the script).
{
  home.stateVersion = "26.05";

  # Files in dotfiles/ are linked read-only from the Nix store: edit them in the repo, then switch.
  xdg.configFile."ghostty/config".source = ../dotfiles/ghostty/config;
  xdg.configFile."herdr/config.toml".source = ../dotfiles/herdr/config.toml;

  programs.zsh = {
    enable = true;
    initContent = builtins.readFile ../dotfiles/zsh/keybindings.zsh;

    # This repo may be public: never put secrets, hosts or IPs in aliases.
    shellAliases = {
      # gs = "git status -sb";
    };
  };
}
