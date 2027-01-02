{
  description = "Tokamak, a KDE Plasma fork, built from source";

  inputs.nixpkgs.url = "https://channels.nixos.org/nixos-unstable/nixexprs.tar.zst";

  outputs =
    { self, nixpkgs }:
    let
      inherit (nixpkgs) lib;

      system = "x86_64-linux";

      pkgs = nixpkgs.legacyPackages.${system};

      versionOf =
        name:
        let
          result = builtins.tryEval (pkgs.kdePackages.${name}.version or null);
        in
        if result.success then result.value else null;

      releaseSet =
        set: builtins.attrNames (lib.importJSON "${nixpkgs}/pkgs/kde/generated/sources/${set}.json");
    in
    {
      overlays.default = import ./overlay.nix;

      nixosModules.default = import ./module.nix self;

      nixosConfigurations.iso = lib.nixosSystem {
        inherit system;
        modules = [
          self.nixosModules.default
          ./iso.nix
        ];
      };

      legacyPackages.${system} = import nixpkgs {
        inherit system;
        overlays = [ self.overlays.default ];
      };

      # Packages for the binary cache, without the config files that a system build adds.
      hydraJobs.${system} =
        let
          inherit (self.legacyPackages.${system}) calamares-nixos kdePackages tokamak-mesa;

          installed = lib.filter (
            package: kdePackages ? ${lib.getName package}
          ) self.nixosConfigurations.iso.config.environment.systemPackages;
        in
        lib.listToAttrs (map (package: lib.nameValuePair (lib.getName package) package) installed)
        // {
          inherit calamares-nixos tokamak-mesa;
          inherit (kdePackages) ksshaskpass;
        };

      # Input of scripts/update.py.
      upstream = {
        versions =
          lib.filterAttrs (_: version: version != null) (
            lib.genAttrs (builtins.attrNames pkgs.kdePackages) versionOf
          )
          // {
            mesa = pkgs.mesa.version;
          };

        paths = lib.mapAttrs (_: project: project.repo_path) (
          lib.importJSON "${nixpkgs}/pkgs/kde/generated/projects.json"
        );

        master = releaseSet "frameworks" ++ releaseSet "plasma" ++ [ "kemoji" ];
      };

      packages.${system} = {
        iso = self.nixosConfigurations.iso.config.system.build.isoImage;

        update = pkgs.writeShellApplication {
          name = "tokamak-update";
          runtimeInputs = [
            pkgs.git
            pkgs.python3
          ];
          text = ''exec python3 -I ./scripts/update.py "$@"'';
        };
      };

      formatter.${system} = pkgs.nixfmt;
    };
}
