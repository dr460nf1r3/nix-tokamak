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

    specialisation = {
      enable = lib.mkEnableOption "a separate boot entry with Tokamak, which leaves the normal system unchanged";

      user = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        example = "tokamak";
        description = ''
          Name of an additional user that exists only in the specialisation.
          Declare its password in `specialisation.tokamak.configuration`, because
          NixOS forgets one set with `passwd` when the normal system starts.
        '';
      };
    };
  };

  config = lib.mkMerge [
    (lib.mkIf cfg.specialisation.enable {
      specialisation.tokamak.configuration = {
        services.desktopManager.tokamak.enable = true;

        users.users = lib.mkIf (cfg.specialisation.user != null) {
          ${cfg.specialisation.user} = {
            isNormalUser = true;
            extraGroups = [ "networkmanager" ];
          };
        };
      };
    })

    (lib.mkIf cfg.enable (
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
    ))
  ];
}
