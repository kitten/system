{ lib
, t3code
, stdenv
, autoPatchelfHook
, dpkg
, makeWrapper
, wrapGAppsHook3
, alsa-lib
, at-spi2-core
, cairo
, cups
, dbus
, desktop-file-utils
, expat
, glib
, gtk3
, gtk4
, libGL
, libgbm
, libnotify
, libpulseaudio
, libsecret
, libx11
, libxcb
, libxcomposite
, libxdamage
, libxext
, libxfixes
, libxkbcommon
, libxrandr
, nspr
, nss
, pango
, pciutils
, pipewire
, speechd-minimal
, systemdLibs
, vulkan-loader
, xdg-utils
, stdenvNoCC
, fetchurl
, unzip
}:

let
  isLinux = stdenv.hostPlatform.isLinux;
  buildStdenv = if isLinux then stdenv else stdenvNoCC;
  sources = {
    aarch64-linux = {
      artifact = "arm64.deb";
      hash = "sha256-jQfiEdTHd2iUVZlMI+DsFGsn1Wq0Q+0sMU2ddDaSJJI=";
    };
    x86_64-linux = {
      artifact = "amd64.deb";
      hash = "sha256-/EmtNr5dfRAb+O947wuzSsZFk9MiLyE3moKOD0OieLo=";
    };
    aarch64-darwin = {
      artifact = "arm64.zip";
      hash = "sha256-hypai4NJwdynX6T8HgPsDqETpNqlvXjlBPzxNSSNmRo=";
    };
    x86_64-darwin = {
      artifact = "x64.zip";
      hash = "sha256-iSVjZsbK6MoH/YTxenc+rI9YgDL07FNqCaasyEI7ipY=";
    };
  };
  source = sources.${buildStdenv.hostPlatform.system};
  appName = "T3 Code (Beta)";
  # The upstream desktop CLI shim runs this entry with Electron in Node mode.
  cliEntry = "apps/server/dist/bin.mjs";
  pname = "t3code-desktop-bin";
  version = "0.1.16";
  upstreamVersion = t3code.version;

  warnIfOutdated = lib.warnIf
    (!(lib.versionOlder upstreamVersion version))
    ("nixpkgs T3 Code ${upstreamVersion} has reached local desktop version ${version}. "
      + "Review lib/pkgs/t3code-desktop-bin.nix.");

  src = fetchurl {
    url = "https://github.com/pingdotgg/t3code/releases/download/v${version}/T3-Code-${version}-${source.artifact}";
    inherit (source) hash;
  };

  meta = {
    description = "T3 Code desktop app from upstream binary releases";
    homepage = "https://t3.codes";
    license = lib.licenses.mit;
    platforms = builtins.attrNames sources;
    mainProgram = "t3code-desktop";
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
in
warnIfOutdated (buildStdenv.mkDerivation ({
  inherit pname version src meta;
  dontConfigure = true;
  dontBuild = true;
} // (if isLinux then {
  nativeBuildInputs = [ autoPatchelfHook dpkg makeWrapper wrapGAppsHook3 ];
  buildInputs = [
    alsa-lib at-spi2-core cairo cups dbus expat glib gtk3 libgbm libsecret
    libx11 libxcb libxcomposite libxdamage libxext libxfixes libxkbcommon
    libxrandr nspr nss pango stdenv.cc.cc.lib systemdLibs
  ];
  # Electron loads desktop integration libraries dynamically.
  runtimeDependencies = [
    gtk4 libGL libnotify libpulseaudio libsecret pciutils pipewire speechd-minimal
  ];
  dontUnpack = true;
  dontStrip = true;
  dontWrapGApps = true;

  installPhase = ''
    runHook preInstall

    # Skip musl modules and the other architecture's node-pty prebuild.
    dpkg --fsys-tarfile "$src" | tar -x \
      --exclude='@koromix/koffi-linux-*/musl_*' \
      --exclude='@yuuang/ffi-rs-linux-*-musl' \
      --exclude='node-pty/prebuilds/linux-${if stdenv.hostPlatform.isAarch64 then "x64" else "arm64"}'
    mkdir -p "$out/libexec"
    mv "opt/${appName}" "$out/libexec/t3code"
    ln -sf "${lib.getLib vulkan-loader}/lib/libvulkan.so.1" "$out/libexec/t3code/libvulkan.so.1"
    mv usr/share "$out/share"
    substituteInPlace "$out/share/applications/t3code.desktop" \
      --replace-fail 'Exec="/opt/${appName}/t3code" %U' 'Exec=t3code-desktop %U'

    runHook postInstall
  '';

  preFixup = ''
    app="$out/libexec/t3code"
    makeWrapper "$app/t3code" "$out/bin/t3code-desktop" \
      "''${gappsWrapperArgs[@]}" \
      --suffix PATH : ${lib.makeBinPath [ desktop-file-utils xdg-utils ]} \
      --set-default T3CODE_DESKTOP_LAUNCHER_PATH "$out/bin/t3code-desktop"
    makeWrapper "$app/t3code" "$out/bin/t3" \
      --set ELECTRON_RUN_AS_NODE 1 \
      --add-flag "$app/resources/app.asar/${cliEntry}"
  '';
} else {
  nativeBuildInputs = [ unzip makeWrapper ];
  sourceRoot = ".";
  # Preserve upstream's signed bundle, including its native helpers.
  dontFixup = true;

  installPhase = ''
    runHook preInstall
    mkdir -p "$out/Applications" "$out/bin"
    cp -R "${appName}.app" "$out/Applications/"
    bundle="$out/Applications/${appName}.app/Contents"
    executable="$bundle/MacOS/${appName}"
    makeWrapper "$executable" "$out/bin/t3code-desktop"
    makeWrapper "$executable" "$out/bin/t3" \
      --set ELECTRON_RUN_AS_NODE 1 \
      --add-flag "\"$bundle/Resources/app.asar/${cliEntry}\""
    runHook postInstall
  '';
})))
