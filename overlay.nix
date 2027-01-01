final: prev:
let
  inherit (prev) lib;

  pins = lib.importJSON ./pins.json;

  # GNU patch rejects the binary hunks in some of the patches.
  # A separate derivation would put a full copy of every source into the binary cache.
  # builtins.path keeps other changes to this repo from rebuilding everything.
  applyPatch =
    pname:
    let
      file = ./patches + "/${pname}.patch";
    in
    lib.optionalString (builtins.pathExists file) ''
      ${lib.getExe final.buildPackages.gitMinimal} apply --whitespace=nowarn ${builtins.path { path = file; }}
    '';

  updateScript = pname: [
    "scripts/update.py"
    pname
  ];

  kdeSource =
    _: pin:
    final.fetchFromGitLab {
      domain = "invent.kde.org";
      owner = dirOf pin.path;
      repo = baseNameOf pin.path;
      inherit (pin) rev hash;
    }
    // {
      inherit (pin) version;
    };

  sources = lib.mapAttrs kdeSource pins.kde;

  fixes = import ./fixes.nix final;

  overrideKde =
    args:
    let
      src = sources.${args.pname};
      pin = pins.kde.${args.pname};
    in
    if sources ? ${args.pname} then
      args
      // (fixes.${args.pname} or (_: { })) args
      // {
        inherit src;
        inherit (pin) version;
        prePatch = applyPatch args.pname + args.prePatch or "";
        passthru = args.passthru or { } // {
          updateScript = updateScript args.pname;
        };
      }
      // lib.optionalAttrs (args ? cargoDeps) {
        cargoDeps = final.rustPlatform.fetchCargoVendor {
          inherit (args) pname cargoRoot;
          inherit (pin) version;
          inherit src;
          prePatch = applyPatch args.pname;
          hash = pin.cargoHash or lib.fakeHash;
        };
      }
    else
      args;

  tokamakSource =
    pname:
    final.fetchgit {
      url = "https://tokam.ac/source/git/${pname}.git";
      inherit (pins.tokamak.${pname}) rev hash;
    }
    // {
      inherit (pins.tokamak.${pname}) version;
    };

  # overrideScope drops the override that python-packages.nix calls.
  patchQt =
    qt6:
    qt6.overrideScope (
      _: qprev:
      lib.genAttrs pins.qt (
        pname:
        qprev.${pname}.overrideAttrs (old: {
          prePatch = applyPatch pname + old.prePatch or "";
          separateDebugInfo = false;
        })
      )
      // {
        qtModule = args: qprev.qtModule ({ separateDebugInfo = false; } // args);
        # Gradient ignores the timeout in meta and stops builds after four hours.
        qtwebengine = qprev.qtwebengine.overrideAttrs (old: {
          inherit (old.meta) timeout;
        });
      }
    )
    // {
      override = args: patchQt (qt6.override args);
    };
in
{
  qt6 = patchQt prev.qt6;

  libsForQt5 = prev.libsForQt5.overrideScope (
    _: qprev: {
      __internalKF5 = qprev.__internalKF5.overrideScope (
        _: kf5prev: {
          kwayland = kf5prev.kwayland.overrideAttrs fixes.kwayland;
        }
      );
    }
  );

  kdePackages = prev.kdePackages.overrideScope (
    kfinal: kprev: {
      sources = kprev.sources // sources;

      mkKdeDerivation = args: kprev.mkKdeDerivation ({ separateDebugInfo = false; } // overrideKde args);

      qca = kprev.qca.overrideAttrs { separateDebugInfo = false; };

      tokamak-theme = kfinal.callPackage ./pkgs/tokamak-theme.nix {
        src = tokamakSource "tokamak-theme";
        session = tokamakSource "tokamak-system";
        updateScript = updateScript "tokamak-theme";
      };

      tokamak-office = kfinal.callPackage ./pkgs/tokamak-office.nix {
        src = tokamakSource "tokamak-office";
        updateScript = updateScript "tokamak-office";
      };

      plasma-studio = kfinal.callPackage ./pkgs/plasma-studio.nix {
        src = sources.plasma-studio;
        prePatch = applyPatch "plasma-studio";
        updateScript = updateScript "plasma-studio";
      };
    }
  );
}
