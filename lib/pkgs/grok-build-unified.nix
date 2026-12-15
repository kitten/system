{ lib, stdenvNoCC, fetchurl, installShellFiles }:

let
  version = "2.0.21";
  canExecute = stdenvNoCC.buildPlatform.canExecute stdenvNoCC.hostPlatform;
  sources = {
    aarch64-darwin = {
      target = "macos-aarch64";
      hash = "sha256-xPkGiWlknysWJT79I3NI2T803QbU9CNCLnVvFJqGYuk=";
    };
    x86_64-darwin = {
      target = "macos-x86_64";
      hash = "sha256-5Ww7eitR2Py/hYANWl2W0lVxj/Luq8u1i0guZD9iIAo=";
    };
    aarch64-linux = {
      target = "linux-aarch64";
      hash = "sha256-jy8Ib/pwf3eA+GM/DvJSV9lj5B81OnaKDweXCRgNyCU=";
    };
    x86_64-linux = {
      target = "linux-x86_64";
      hash = "sha256-wuHg6bL9xz4iynULc5Zh6TfyNa5YE90sRUnDUPVbwIo=";
    };
  };
  source = sources.${stdenvNoCC.hostPlatform.system};
in
stdenvNoCC.mkDerivation {
  pname = "grok-build-unified";
  inherit version;

  src = fetchurl {
    url = "https://x.ai/cli/unified/agent-host-${version}-${source.target}";
    inherit (source) hash;
  };

  nativeBuildInputs = lib.optional canExecute installShellFiles;
  dontUnpack = true;
  dontBuild = true;
  # Linux builds are static and the macOS binaries are signed.
  dontFixup = true;

  installPhase = ''
    runHook preInstall
    install -Dm755 "$src" "$out/bin/grok"
    ln -s grok "$out/bin/agent"
    ln -s grok "$out/bin/cursor-agent"
    runHook postInstall
  '';

  postInstall = lib.optionalString canExecute ''
    export HOME="$TMPDIR/home"
    mkdir -p "$HOME"
    for shell in bash fish zsh; do
      "$out/bin/grok" completions "$shell" > "grok.$shell"
    done
    installShellCompletion --bash grok.bash --fish grok.fish --zsh grok.zsh
  '';

  doInstallCheck = canExecute;
  installCheckPhase = ''
    runHook preInstallCheck
    for command in grok agent cursor-agent; do
      "$out/bin/$command" --version | grep -F 'grok ${version} ' | grep -F '[unified]'
    done
    "$out/bin/grok" mcp login --help > /dev/null
    runHook postInstallCheck
  '';

  meta = {
    description = "Grok Build CLI with the unified Cursor agent harness";
    homepage = "https://docs.grok.com/build/whats-new";
    license = lib.licenses.unfreeRedistributable;
    platforms = builtins.attrNames sources;
    mainProgram = "grok";
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
