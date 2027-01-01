{
  lib,
  mkKdeDerivation,
  qtdeclarative,
}:
mkKdeDerivation {
  pname = "kemoji";

  extraBuildInputs = [ qtdeclarative ];

  meta.license = with lib.licenses; [
    lgpl2Plus
    unicode-30
  ];
}
