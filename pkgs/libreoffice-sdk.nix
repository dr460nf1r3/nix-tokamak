{
  lib,
  stdenv,
  boost,
  libreoffice-unwrapped,
}:
stdenv.mkDerivation {
  pname = "libreoffice-sdk";
  inherit (libreoffice-unwrapped) version src;

  unpackPhase = ''
    tar --extract --file $src --strip-components 1 --wildcards '*/codemaker/*' '*/config_host/*' '*/include/*'
  '';

  buildInputs = [ boost ];

  buildPhase = ''
    runHook preBuild

    for config in config_host/*.h.in; do
      cp "$config" "''${config%.in}"
    done

    sed -E \
      -e 's/^#undef (SAL_TYPES_ALIGNMENT([0-9])).*/#define \1 \2/' \
      -e 's/^#undef (SAL_TYPES_SIZEOFSHORT).*/#define \1 2/' \
      -e 's/^#undef (SAL_TYPES_SIZEOFINT).*/#define \1 4/' \
      -e 's/^#undef (SAL_TYPES_SIZEOF(LONG|LONGLONG|POINTER)).*/#define \1 8/' \
      config_host/config_typesizes.h.in > include/sal/typesizes.h

    $CXX -std=c++20 -O2 -DLINUX -DUNX -DCPPU_ENV=gcc3 -DLIBO_INTERNAL_ONLY \
      -Iinclude -Iconfig_host codemaker/source/{codemaker,commoncpp,cppumaker}/*.cxx -o cppumaker \
      -L${libreoffice-unwrapped}/lib/libreoffice/program \
      -Wl,-rpath,${libreoffice-unwrapped}/lib/libreoffice/program \
      -lunoidllo -l:libuno_salhelpergcc3.so.3 -l:libuno_sal.so.3

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    install -D cppumaker -t $out/bin
    mkdir $out/include
    cp -r include/{com,cppu,cppuhelper,osl,rtl,sal,salhelper,typelib,uno} $out/include

    runHook postInstall
  '';

  meta = {
    description = "UNO headers and code generator for LibreOffice";
    homepage = "https://www.libreoffice.org/";
    license = lib.licenses.mpl20;
    platforms = [ "x86_64-linux" ];
  };
}
