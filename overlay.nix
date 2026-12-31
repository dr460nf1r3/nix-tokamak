final: prev:
let
  inherit (prev) lib;

  pins = lib.importJSON ./pins.json;

  # GNU patch rejects the binary hunks in some of the patches.
  # builtins.path keeps other changes to this repo from rebuilding everything.
  patched =
    pname: src:
    let
      file = ./patches + "/${pname}.patch";

      patch = builtins.path { path = file; };
    in
    if builtins.pathExists file then
      final.stdenvNoCC.mkDerivation {
        name = "${pname}-tokamak-source";
        inherit src;
        nativeBuildInputs = [ final.buildPackages.gitMinimal ];
        dontConfigure = true;
        dontBuild = true;
        dontFixup = true;
        installPhase = ''
          git apply --whitespace=nowarn ${patch}
          cp -R . $out
        '';
      }
    else
      src;

  updateScript = pname: [
    "scripts/update.py"
    pname
  ];

  kdeSource =
    pname: pin:
    patched pname (
      final.fetchFromGitLab {
        domain = "invent.kde.org";
        owner = dirOf pin.path;
        repo = baseNameOf pin.path;
        inherit (pin) rev hash;
      }
    )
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
        passthru = args.passthru or { } // {
          updateScript = updateScript args.pname;
        };
      }
      // lib.optionalAttrs (args ? cargoDeps) {
        cargoDeps = final.rustPlatform.fetchCargoVendor {
          inherit (args) pname cargoRoot;
          inherit (pin) version;
          inherit src;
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
          src = patched pname old.src;
          separateDebugInfo = false;
        })
      )
      // {
        qtModule = args: qprev.qtModule ({ separateDebugInfo = false; } // args);
      }
    )
    // {
      override = args: patchQt (qt6.override args);
    };
in
{
  qt6 = patchQt prev.qt6;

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
        updateScript = updateScript "plasma-studio";
      };
    }
  );
}
