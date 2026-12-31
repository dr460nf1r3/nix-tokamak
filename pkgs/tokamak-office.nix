{
  lib,
  stdenv,
  cmake,
  ninja,
  pkg-config,
  wrapQtAppsHook,
  qtbase,
  qtdeclarative,
  qtshadertools,
  qtsvg,
  qtwebengine,
  karchive,
  kconfigwidgets,
  kcoreaddons,
  kguiaddons,
  ki18n,
  kiconthemes,
  kio,
  kirigami,
  kirigami-addons,
  kwindowsystem,
  layer-shell-qt,
  purpose,
  qqc2-desktop-style,
  cups,
  poppler-utils,
  libreoffice-unwrapped,
  src,
  updateScript,
}:
let
  libreoffice = libreoffice-unwrapped.overrideAttrs (old: {
    configureFlags = lib.remove "--disable-odk" old.configureFlags ++ [ "--enable-odk" ];
  });

  libreofficeDir = "${libreoffice}/lib/libreoffice";
in
stdenv.mkDerivation {
  pname = "tokamak-office";
  inherit (src) version;
  inherit src;

  nativeBuildInputs = [
    cmake
    ninja
    pkg-config
    wrapQtAppsHook
  ];

  buildInputs = [
    qtbase
    qtdeclarative
    qtshadertools
    qtsvg
    qtwebengine
    karchive
    kconfigwidgets
    kcoreaddons
    kguiaddons
    ki18n
    kiconthemes
    kio
    kirigami
    kirigami-addons
    kwindowsystem
    layer-shell-qt
    purpose
    qqc2-desktop-style
  ];

  cmakeFlags = [
    (lib.cmakeBool "BUILD_TESTING" false)
    (lib.cmakeFeature "LIBREOFFICE_PROGRAM_DIR" "${libreofficeDir}/program")
    (lib.cmakeFeature "LIBREOFFICE_INCLUDE_DIR" "${libreofficeDir}/sdk/include")
    (lib.cmakeFeature "LIBREOFFICEKIT_INCLUDE_DIR" "${libreoffice}/include")
    (lib.cmakeFeature "CPPUMAKER" "${libreofficeDir}/sdk/bin/cppumaker")
  ];

  qtWrapperArgs = [
    "--prefix PATH : ${
      lib.makeBinPath [
        cups
        poppler-utils
      ]
    }"
  ];

  passthru = { inherit libreoffice updateScript; };

  meta = {
    description = "Text documents, spreadsheets and presentations with LibreOffice as the engine";
    homepage = "https://tokam.ac/source/tokamak-office/";
    license = lib.licenses.gpl2Plus;
    mainProgram = "tokamak-office";
    platforms = lib.platforms.linux;
  };
}
