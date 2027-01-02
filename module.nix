self:
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.desktopManager.tokamak;

  inherit (pkgs) kdePackages;

  theme = kdePackages.tokamak-theme;
in
{
  options.services.desktopManager.tokamak = {
    enable = lib.mkEnableOption "Tokamak, a KDE Plasma fork";

    style.enable = lib.mkEnableOption "the Tokamak look as the default" // {
      default = true;
    };
  };

  config = lib.mkIf cfg.enable (
    lib.mkMerge [
      {
        nixpkgs.overlays = [ self.overlays.default ];

        services.desktopManager.plasma6.enable = true;

        hardware.graphics.package = pkgs.tokamak-mesa;

        # Loaded at runtime by video wallpapers and the weather applet.
        environment.systemPackages = [
          kdePackages.qtmultimedia
          kdePackages.qtgraphs
        ];

        security.pam.services = lib.genAttrs [ "kde-pin" "kde-pattern" ] (_: {
          text = "auth required ${kdePackages.kscreenlocker}/lib/security/pam_kscreenlocker_pin.so";
        });
      }

      (lib.mkIf cfg.style.enable {
        environment = {
          systemPackages = [
            theme
            kdePackages.union
          ];

          etc = lib.genAttrs' [ "kdeglobals" "kwinrc" "plasmarc" ] (
            name: lib.nameValuePair "xdg/${name}" { source = "${theme}/etc/xdg/${name}"; }
          );

          sessionVariables.QT_QUICK_CONTROLS_STYLE = "org.kde.union";
        };

        fonts.packages = [ theme ];
      })
    ]
  );
}
