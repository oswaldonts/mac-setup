{ pkgs, lib, ... }:

{
  # Determinate Nix manages the Nix daemon itself, so nix-darwin must not.
  nix.enable = false;

  # Only the command-line tools (the formulae). The apps (casks) stay on the host Mac, in the Brewfile.
  nixpkgs.config.allowUnfreePredicate = pkg: builtins.elem (lib.getName pkg) [ "claude-code" ];

  environment.systemPackages = with pkgs; [
    claude-code
    codex
    herdr
    tailscale
    wireguard-tools
    proton-pass-cli
  ];

  system.stateVersion = 6;
}
