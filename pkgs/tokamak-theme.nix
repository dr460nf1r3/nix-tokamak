{
  lib,
  stdenv,
  cmake,
  extra-cmake-modules,
  kpackage,
  qtbase,
  src,
  session,
  updateScript,
}:
stdenv.mkDerivation {
  pname = "tokamak-theme";
  inherit (src) version;
  inherit src;

  # Finding Qt fails in CMake unless a compiler language is enabled.
  postPatch = ''
    substituteInPlace CMakeLists.txt --replace-fail "LANGUAGES NONE" "LANGUAGES CXX"
  '';

  nativeBuildInputs = [
    cmake
    extra-cmake-modules
  ];

  buildInputs = [
    kpackage
    qtbase
  ];

  cmakeFlags = [ "-DBUILD_TESTING=OFF" ];

  dontWrapQtApps = true;

  postInstall = ''
    mkdir -p $out/etc
    cp -r ${session}/session/xdg $out/etc/xdg
    substituteInPlace $out/etc/xdg/plasmarc --replace-fail /opt/tokamak $out
  '';

  passthru = { inherit updateScript; };

  meta = {
    description = "Icons, wallpapers, colour schemes and global themes of Tokamak";
    homepage = "https://tokam.ac/source/tokamak-theme/";
    license = with lib.licenses; [
      bsd2
      gpl2Plus
      lgpl2Plus
      lgpl3Plus
      mit
      ofl
    ];
    platforms = lib.platforms.linux;
  };
}
