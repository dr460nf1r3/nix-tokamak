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

  kde-gtk-config = args: {
    patches = dropPatches [ "0001-gsettings-schemas-path.patch" ] args;
    postPatch = appendPostPatch args ''
      substituteInPlace kded/gtkconfig.cpp \
        --replace-fail '    restoreHighContrast();' \
          '    qputenv("XDG_DATA_DIRS", QByteArray(GSETTINGS_SCHEMAS_PATH ":") + qgetenv("XDG_DATA_DIRS"));
          restoreHighContrast();'
    '';
  };

  kinfocenter = args: {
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
  };

  plasma-bigscreen = addInputs [ kdePackages.qtwayland ];

  plasma-desktop = args: {
    patches = dropPatches [ "no-discover-shortcut.patch" ] args;
    postPatch = appendPostPatch args ''
      substituteInPlace applets/taskmanager/main.xml \
        --replace-fail 'applications:org.kde.discover.desktop,' ""
    '';
  };

  plasma-dialer = addInputs [
    kdePackages.pulseaudio-qt
    kdePackages.qtwayland
  ];

  plasma-keyboard = addInputs [ kdePackages.qtwayland ];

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
    };

  union = addInputs [
    kdePackages.kdecoration
    kdePackages.kwindowsystem
    kdePackages.plasma-wayland-protocols
    kdePackages.qtwayland
    pkgs.wayland
  ];
}
