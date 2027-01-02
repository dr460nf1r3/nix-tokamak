{ cargoVendor }:
pkgs:
let
  inherit (pkgs) lib kdePackages;

  patchName = patch: patch.name or (baseNameOf patch);

  dropPatches = names: args: lib.filter (patch: !lib.elem (patchName patch) names) args.patches;

  dropFiles =
    name: files: args:
    map (
      patch:
      if patchName patch == name then
        pkgs.runCommand name { nativeBuildInputs = [ pkgs.buildPackages.patchutils ]; } ''
          filterdiff ${lib.concatMapStringsSep " " (file: "-x '*/${file}'") files} ${patch} > $out
        ''
      else
        patch
    ) args.patches;

  appendPostPatch = args: text: args.postPatch or "" + text;

  addInputs = inputs: args: {
    extraBuildInputs = args.extraBuildInputs or [ ] ++ inputs;
  };

  # For QML modules, which the importing package needs at runtime too.
  propagateInputs = inputs: args: {
    extraPropagatedBuildInputs = args.extraPropagatedBuildInputs or [ ] ++ inputs;
  };
in
{
  extra-cmake-modules = args: {
    patches = dropPatches [ "search-qml.patch" ] args;
  };

  kauth = args: {
    patches = dropPatches [ "fix-paths.patch" ] args;
    postPatch = appendPostPatch args ''
      substituteInPlace KF6AuthConfig.cmake.in \
        --replace-fail '"@KAUTH_POLICY_FILES_INSTALL_DIR@"' '"''${KDE_INSTALL_DATADIR}/polkit-1/actions"' \
        --replace-fail '"@KAUTH_HELPER_INSTALL_DIR@"' '"''${KDE_INSTALL_LIBEXECDIR}"'
    '';
  };

  kde-gtk-config =
    args:
    addInputs [ pkgs.gtk4 ] args
    // {
      patches = dropPatches [ "0001-gsettings-schemas-path.patch" ] args;
      postPatch = appendPostPatch args ''
        substituteInPlace kded/gtkconfig.cpp \
          --replace-fail '    restoreHighContrast();' \
            '    qputenv("XDG_DATA_DIRS", QByteArray(GSETTINGS_SCHEMAS_PATH ":") + qgetenv("XDG_DATA_DIRS"));
            restoreHighContrast();'
      '';
    };

  kinfocenter = args: {
    # The postPatch of nixpkgs looks for "aha" between spaces.
    prePatch = ''
      substituteInPlace kcms/firmware_security/fwupdmgr.sh --replace-fail '| aha' '| aha '
    '';
    patches = dropFiles "0001-tool-paths.patch" [
      "kcms/firmware_security/main.cpp"
      "kcms/network/main.cpp"
    ] args;
    postPatch = appendPostPatch args ''
      substituteInPlace kcms/{firmware_security,network}/main.cpp \
        --replace-fail '"aha"' '"${lib.getExe pkgs.aha}"'
      substituteInPlace kcms/network/main.cpp \
        --replace-fail 'u"ip"_s' 'u"${lib.getExe' pkgs.iproute2 "ip"}"_s'
    '';
  };

  # The check cannot see the QML modules that Kirigami registers at runtime.
  kirigami = _: {
    dontQmlLint = true;
  };

  krdp = args: {
    patches = dropPatches [ "hardcode-openssl-path.patch" ] args;
  };

  kscreen = propagateInputs [ kdePackages.plasma-workspace ];

  kscreenlocker =
    args:
    addInputs [ pkgs.libxcrypt ] args
    // {
      extraNativeBuildInputs = args.extraNativeBuildInputs or [ ] ++ [ pkgs.buildPackages.pkg-config ];
    };

  # The patched protocol puts a new event before the two that KWayland handles.
  kwayland = args: {
    postPatch = appendPostPatch args ''
      substituteInPlace src/client/plasmashell.cpp \
        --replace-fail 's_listener = {autoHidingPanelHiddenCallback,' \
          's_listener = {[](void *, org_kde_plasma_surface *, int32_t, int32_t) { }, autoHidingPanelHiddenCallback,'
    '';
  };

  kwin = args: {
    patches = dropPatches [
      "plasma-setup-xwayland-path.patch"
      "610e4f3b0fa4c97838f28c981321e8ec2068aef2.diff"
    ] args;
    extraNativeBuildInputs = args.extraNativeBuildInputs or [ ] ++ [ pkgs.buildPackages.shaderc ];
  };

  # The patch orders a build target that has a new name now.
  libplasma =
    args:
    propagateInputs [ kdePackages.union ] args
    // {
      patches = dropPatches [ "rb-extracomponents.patch" ] args;
    };

  plasma-bigscreen = addInputs [ kdePackages.qtwayland ];

  plasma-desktop = args: {
    patches = dropPatches [ "no-discover-shortcut.patch" ] args;
    postPatch = appendPostPatch args ''
      substituteInPlace applets/taskmanager/main.xml \
        --replace-fail 'applications:org.kde.discover.desktop,' ""
    '';
    # See plasma-workspace.
    postInstall = args.postInstall or "" + ''
      rm -r $out/share/wayland-sessions
    '';
  };

  plasma-dialer = addInputs [
    kdePackages.pulseaudio-qt
    kdePackages.qtwayland
  ];

  plasma-keyboard = addInputs [
    kdePackages.kemoji
    kdePackages.plasma-wayland-protocols
    kdePackages.qtmultimedia
    kdePackages.qtwayland
    pkgs.anthy
    pkgs.libchewing
    pkgs.libhangul
    pkgs.libpinyin
    pkgs.libxkbcommon
    pkgs.wayland
  ];

  plasma-login-manager =
    args:
    let
      extraCargoDeps = cargoVendor "plasma-login-manager" "src/failure" "extraCargoHash";
    in
    addInputs [
      pkgs.corrosion
      pkgs.libxau
      pkgs.systemd
    ] args
    // {
      cargoRoot = "src/daemon/pam_plasmalogin_loadkey";
      extraNativeBuildInputs = args.extraNativeBuildInputs or [ ] ++ [
        pkgs.buildPackages.cargo
        pkgs.buildPackages.rustc
        pkgs.rustPlatform.bindgenHook
        pkgs.rustPlatform.cargoSetupHook
      ];
      postPatch = appendPostPatch args ''
        cp -rn ${extraCargoDeps}/source-registry-0/. $cargoDepsCopy/source-registry-0/
        substituteInPlace src/daemon/pam_plasmalogin_loadkey/src/lib.rs \
          --replace-fail /usr/bin/systemd-creds ${lib.getExe' pkgs.systemd "systemd-creds"}
        substituteInPlace src/failure/src/main.rs \
          --replace-fail /usr/share/locale $out/share/locale
      '';
      passthru = { inherit extraCargoDeps; };
    };

  plasma-nm = addInputs [
    kdePackages.bluez-qt
    pkgs.p11-kit
  ];

  plasma-vault =
    args:
    addInputs [ kdePackages.kpty ] args
    // {
      patches = dropFiles "hardcode-paths.patch" [ "kded/engine/vault.cpp" ] args;
      postPatch = appendPostPatch args ''
        substituteInPlace kded/engine/vault.cpp \
          --replace-fail '"lsof"' '"${lib.getExe pkgs.lsof}"'
      '';
    };

  plasma-workspace =
    args:
    addInputs [ kdePackages.purpose ] args
    // {
      patches = dropFiles "dependency-paths.patch" [
        "kfontinst/kcmfontinst/FcQuery.cpp"
        "plasma-setup-xwayland/main.cpp"
      ] args;
      postPatch = appendPostPatch args ''
        substituteInPlace kfontinst/manager/FcQuery.cpp \
          --replace-fail '"fc-match"' '"${lib.getExe' pkgs.fontconfig "fc-match"}"'
        substituteInPlace startkde/kded-x11/configurator/configurator.cpp \
          --replace-fail '"xrdb"' '"${lib.getExe pkgs.xrdb}"'
      '';
      # KDE moved the login session to plasma-desktop, where its paths are wrong for Nix.
      # The Plasma module of nixpkgs still takes it from here.
      postInstall = args.postInstall + ''
        session=$out/share/wayland-sessions/plasma.desktop
        install -Dm644 ${kdePackages.sources.plasma-desktop}/login-sessions/plasmawayland.desktop.cmake $session
        substituteInPlace $session \
          --replace-fail '@CMAKE_INSTALL_FULL_LIBEXECDIR@' "$out/libexec" \
          --replace-fail "\''${CMAKE_INSTALL_FULL_BINDIR}" "$out/bin" \
          --replace-fail "\''${PROJECT_VERSION}" "$version"
      '';
      # The check wants a module of plasma-pa, which needs plasma-workspace to build.
      dontQmlLint = true;
    };

  # It also ships styles for modules that exist only at runtime or in kirigami-addons.
  union =
    args:
    addInputs [
      kdePackages.kdecoration
      kdePackages.kwindowsystem
      kdePackages.plasma-wayland-protocols
      kdePackages.qtwayland
      pkgs.wayland
    ] args
    // propagateInputs [ kdePackages.kirigami-addons ] args
    // {
      dontQmlLint = true;
    };

  xdg-desktop-portal-kde = addInputs [ pkgs.libei ];
}
