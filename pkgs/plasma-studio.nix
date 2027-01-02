{
  lib,
  stdenv,
  cmake,
  ninja,
  pkg-config,
  wrapQtAppsHook,
  qtbase,
  qtdeclarative,
  qtmultimedia,
  qtquick3d,
  qtshadertools,
  kconfigwidgets,
  kguiaddons,
  ki18n,
  kiconthemes,
  kirigami,
  qqc2-desktop-style,
  exiv2,
  ffmpeg,
  fontconfig,
  libdrm,
  libglvnd,
  libraw,
  libsecret,
  libva,
  nv-codec-headers-13,
  zlib,
  src,
  prePatch,
  updateScript,
}:
stdenv.mkDerivation {
  pname = "plasma-studio";
  inherit (src) version;
  inherit src prePatch;

  nativeBuildInputs = [
    cmake
    ninja
    pkg-config
    wrapQtAppsHook
  ];

  buildInputs = [
    qtbase
    qtdeclarative
    qtmultimedia
    qtquick3d
    qtshadertools
    kconfigwidgets
    kguiaddons
    ki18n
    kiconthemes
    kirigami
    qqc2-desktop-style
    exiv2
    ffmpeg
    fontconfig
    libdrm
    libglvnd
    libraw
    libsecret
    libva
    nv-codec-headers-13
    zlib
  ];

  # CMake copies the QML plugins from the build directory and keeps their build RPATH.
  preFixup = ''
    find $out/lib/qt6/qml -name '*.so' \
      -exec patchelf --shrink-rpath --allowed-rpath-prefixes "$NIX_STORE" {} +
  '';

  passthru = { inherit updateScript; };

  meta = {
    description = "Video, photo, vector graphics and 3D editor";
    homepage = "https://invent.kde.org/niccolove/plasma-studio";
    license = lib.licenses.gpl2Plus;
    mainProgram = "plasmastudio";
    platforms = lib.platforms.linux;
  };
}
