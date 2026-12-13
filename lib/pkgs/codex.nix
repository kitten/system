self: super:
let
  version = "0.177.4";
  upstreamVersion = super.codex.version;
  inherit (self) lib stdenvNoCC;
  inherit (stdenvNoCC.hostPlatform) isLinux system;

  sources = {
    aarch64-darwin = {
      target = "aarch64-apple-darwin";
      hash = "sha256-Hy8sNDeJR2NRhWzizTIIxUerV5NfRqVaZsSUpuXJtxI=";
    };
    x86_64-darwin = {
      target = "x86_64-apple-darwin";
      hash = "sha256-dhakRWu4pEacYPOT50eQvvWwmWTNsf5a16HlA9Ry4So=";
    };
    aarch64-linux = {
      target = "aarch64-unknown-linux-musl";
      hash = "sha256-6TohP5Hl3mb+dx9UMyOumaF/OU4m8AhunVMyvKTJUQ8=";
    };
    x86_64-linux = {
      target = "x86_64-unknown-linux-musl";
      hash = "sha256-2ufKR/nNKDXE5tfI+E2Pnc82M7Ti9V93KXxA13CM1ls=";
    };
  };
  source = sources.${system};
  canExecute = stdenvNoCC.buildPlatform.canExecute stdenvNoCC.hostPlatform;

  warnIfOutdated = lib.warnIf
    (!(lib.versionOlder upstreamVersion version))
    ("nixpkgs Codex ${upstreamVersion} has reached local version ${version}. "
      + "Review lib/pkgs/codex.nix.");
in
warnIfOutdated (stdenvNoCC.mkDerivation {
  pname = "codex";
  inherit version;

  src = self.fetchurl {
    url = "https://github.com/openai/codex/releases/download/rust-v${version}/codex-package-${source.target}.tar.zst";
    inherit (source) hash;
  };

  nativeBuildInputs = [ self.zstd ]
    ++ lib.optional isLinux self.autoPatchelfHook
    ++ lib.optional canExecute self.installShellFiles;

  dontUnpack = true;
  dontConfigure = true;
  dontBuild = true;
  dontStrip = true;
  dontPatchELF = true;
  # Keep the signed macOS executables and their runtime layout intact.
  dontFixup = !isLinux;

  installPhase = ''
    runHook preInstall
    mkdir -p "$out"
    tar --zstd -xf "$src" -C "$out"
    runHook postInstall
  '';

  postInstall = lib.optionalString canExecute ''
    (
      export CODEX_HOME="$PWD/codex-home"
      export TMPDIR="$PWD/codex-tmp"
      mkdir -p "$CODEX_HOME" "$TMPDIR"
      for shell in bash fish zsh; do
        "$out/bin/codex" completion "$shell" > "codex.$shell"
      done
      installShellCompletion --bash codex.bash --fish codex.fish --zsh codex.zsh
    )
  '';

  # The Linux CLI is static, but the bundled voice runtime uses shared libraries.
  preFixup = lib.optionalString isLinux ''
    addAutoPatchelfSearchPath "$out/codex-resources/voice/lib"
  '';

  doInstallCheck = canExecute;
  nativeInstallCheckInputs = [ self.versionCheckHook ];

  meta = {
    inherit (super.codex.meta) description homepage license mainProgram;
    platforms = builtins.attrNames sources;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
})
