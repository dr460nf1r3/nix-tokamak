{
  lib,
  stdenvNoCC,
  cmake,
  extra-cmake-modules,
  kpackage,
  src,
  session,
  updateScript,
}:
stdenvNoCC.mkDerivation {
  pname = "tokamak-theme";
  inherit (src) version;
  inherit src;

  nativeBuildInputs = [
    cmake
    extra-cmake-modules
  ];

  buildInputs = [ kpackage ];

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
