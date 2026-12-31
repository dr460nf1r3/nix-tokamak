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
  nv-codec-headers,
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
    nv-codec-headers
    zlib
  ];

  passthru = { inherit updateScript; };

  meta = {
    description = "Video, photo, vector graphics and 3D editor";
    homepage = "https://invent.kde.org/niccolove/plasma-studio";
    license = lib.licenses.gpl2Plus;
    mainProgram = "plasmastudio";
    platforms = lib.platforms.linux;
  };
}
