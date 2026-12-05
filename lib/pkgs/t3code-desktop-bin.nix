{ lib, stdenvNoCC, fetchurl, unzip, makeWrapper }:

let
  sources = {
    aarch64-darwin = {
      arch = "arm64";
      hash = "sha256-f0b9KwfJDm/ttiP0clvEAwym6GzoL2mkha1JKMqJNQ0=";
    };
    x86_64-darwin = {
      arch = "x64";
      hash = "sha256-tTXgI1FofrF2lwA8/E5Vtm9u4DEU8R34aDRyTiUUXiA=";
    };
  };
  source = sources.${stdenvNoCC.hostPlatform.system};
in stdenvNoCC.mkDerivation rec {
  pname = "t3code-desktop-bin";
  version = "0.1.13";

  src = fetchurl {
    url = "https://github.com/pingdotgg/t3code/releases/download/v${version}/T3-Code-${version}-${source.arch}.zip";
    inherit (source) hash;
  };

  nativeBuildInputs = [ unzip makeWrapper ];
  sourceRoot = ".";
  dontConfigure = true;
  dontBuild = true;
  # Preserve upstream's signed bundle, including its native helpers.
  dontFixup = true;

  installPhase = ''
    runHook preInstall
    mkdir -p "$out/Applications" "$out/bin"
    cp -R "T3 Code (Beta).app" "$out/Applications/"
    makeWrapper "$out/Applications/T3 Code (Beta).app/Contents/MacOS/T3 Code (Beta)" \
      "$out/bin/t3code-desktop"
    runHook postInstall
  '';

  meta = {
    description = "T3 Code desktop app from upstream binary releases";
    homepage = "https://t3.codes";
    license = lib.licenses.mit;
    platforms = builtins.attrNames sources;
    mainProgram = "t3code-desktop";
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
