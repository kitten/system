{ lib, t3code, stdenvNoCC, fetchurl, makeWrapper }:

let
  version = "0.1.16";
  upstreamVersion = t3code.version;

  warnIfOutdated = lib.warnIf
    (!(lib.versionOlder upstreamVersion version))
    ("nixpkgs T3 Code ${upstreamVersion} has reached local server version ${version}. "
      + "Review lib/pkgs/t3code-server-bin.nix.");
in
warnIfOutdated (stdenvNoCC.mkDerivation {
  pname = "t3code-server-bin";
  inherit version;

  src = fetchurl {
    url = "https://github.com/pingdotgg/t3code/releases/download/v${version}/t3-${version}-darwin-arm64.tar.gz";
    hash = "sha256-qctVo5yY59E16WbtzMIioIx926I8lQ5nMKPgRe/XFLE=";
  };

  nativeBuildInputs = [ makeWrapper ];
  dontConfigure = true;
  dontBuild = true;
  # Preserve the signed executable and its adjacent runtime files.
  dontFixup = true;

  installPhase = ''
    runHook preInstall
    mkdir -p "$out/libexec/t3code"
    cp -pR . "$out/libexec/t3code/"
    makeWrapper "$out/libexec/t3code/t3" "$out/bin/t3"
    runHook postInstall
  '';

  meta = {
    description = "T3 Code standalone server and CLI from upstream binary releases";
    homepage = "https://t3.codes";
    license = lib.licenses.mit;
    platforms = [ "aarch64-darwin" ];
    mainProgram = "t3";
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
})
