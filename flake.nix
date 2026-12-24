{
  description = "mac-setup: declarative macOS config (nix-darwin)";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    nix-darwin = {
      url = "github:nix-darwin/nix-darwin/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { self, nixpkgs, nix-darwin, home-manager, ... }:
    let
      # The user is whoever runs the switch (SUDO_USER under sudo), so this works on any Mac. Needs --impure.
      user =
        let sudoUser = builtins.getEnv "SUDO_USER"; in
        if sudoUser != "" then sudoUser else builtins.getEnv "USER";
    in {
      # Apply: sudo darwin-rebuild switch --impure --flake .#mac
      darwinConfigurations.mac = nix-darwin.lib.darwinSystem {
        system = "aarch64-darwin";
        modules = [
          ./nix/darwin.nix
          home-manager.darwinModules.home-manager
          {
            system.primaryUser = user;
            users.users.${user}.home = "/Users/${user}";
            home-manager = {
              useGlobalPkgs = true;
              useUserPackages = true;
              backupFileExtension = "bak";   # an existing dotfile is moved to <name>.bak
              users.${user} = import ./nix/home.nix;
            };
          }
        ];
      };
    };
}
