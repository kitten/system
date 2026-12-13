{ lib, config, pkgs, ... }:

with lib;
let
  cfg = config.modules.development.t3code;
  json = pkgs.formats.json { };
  envWrapper = import ../../lib/shell-env-wrapper.nix { inherit lib pkgs; };
  envFiles = envWrapper.runtimeFiles "${config.home.username}-t3code" cfg.environmentFile config.age.secrets;
  environmentDefaults = cfg.environment // {
    T3CODE_TELEMETRY_ENABLED = boolToString cfg.telemetry;
  };
  wrapperArgs = escapeShellArgs (
    [ "--set" "T3CODE_DISABLE_AUTO_UPDATE" "true" ]
    ++ concatLists (mapAttrsToList (name: value: [ "--set-default" name value ]) environmentDefaults)
    ++ envWrapper.wrapperArgs envFiles
  );

  configureSettings = baseDir: name: settings: pkgs.writeShellScript "t3code-${removeSuffix ".json" name}" ''
    set -euo pipefail
    umask 077
    directory=${escapeShellArg "${baseDir}/userdata"}
    file="$directory/${name}"
    mkdir -p "$directory"
    temporary=$(mktemp "$file.XXXXXX")
    trap 'rm -f "$temporary"' EXIT
    touch "$file"
    ${pkgs.jq}/bin/jq -s 'reduce .[] as $settings ({}; . * $settings)' \
      "$file" ${json.generate "t3code-${name}" settings} > "$temporary"
    mv "$temporary" "$file"
  '';
  defaultBaseDir = "${config.home.homeDirectory}/.t3";
  desktopBaseDir = if (cfg.environment.T3CODE_HOME or "") == ""
    then defaultBaseDir
    else cfg.environment.T3CODE_HOME;

  cliPackage = pkgs.runCommand "t3code-cli" { nativeBuildInputs = [ pkgs.makeWrapper ]; } ''
    makeWrapper ${cfg.package}/bin/t3 "$out/bin/t3" ${wrapperArgs}
  '';

  desktopPackage = pkgs.symlinkJoin {
    name = "t3code-desktop-${cfg.desktop.package.version or "unknown"}";
    paths = [ cfg.desktop.package ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      if [ -e "$out/bin/t3code-desktop" ]; then
        rm "$out/bin/t3code-desktop"
        makeWrapper ${cfg.desktop.package}/bin/t3code-desktop "$out/bin/t3code-desktop" \
          ${wrapperArgs} ${optionalString pkgs.stdenv.hostPlatform.isLinux ''--set-default T3CODE_DESKTOP_LAUNCHER_PATH "$out/bin/t3code-desktop"''}
      fi
    '' + (if cfg.cli.enable then ''
      rm -f "$out/bin/t3"
    '' else ''
      if [ -e "$out/bin/t3" ]; then
        rm "$out/bin/t3"
        makeWrapper ${cfg.desktop.package}/bin/t3 "$out/bin/t3" ${wrapperArgs}
      fi
    '') + optionalString pkgs.stdenv.hostPlatform.isDarwin ''
      # Finder launches the bundle executable directly.
      for exe in "$out"/Applications/*.app/Contents/MacOS/*; do
        rm "$exe"
        ln -s "$out/bin/t3code-desktop" "$exe"
      done
    '';
    meta = (cfg.desktop.package.meta or { }) // { mainProgram = "t3code-desktop"; };
  };
in {
  options.modules.development.t3code = {
    environment = mkOption {
      type = types.attrsOf types.str;
      default = {
        T3CODE_CLOUDFLARED_PATH = getExe pkgs.cloudflared;
        T3CODE_CLERK_PUBLISHABLE_KEY = "pk_live_Y2xlcmsudDMuY29kZXMk";
        T3CODE_CLERK_CLI_OAUTH_CLIENT_ID = "hzxSgY2cH10sDU2r";
        T3CODE_RELAY_URL = "https://relay.t3.codes";
      };
      description = "Default runtime environment shared by the T3 wrappers and server. Public configuration only; use environmentFile for credentials.";
    };

    settings = mkOption {
      default = { };
      type = json.type;
      description = "T3 server settings merged on activation; declared values override UI settings.";
    };

    environmentFile = envWrapper.environmentFileOptions [
      ./encrypt/cursor.env.age
      ./encrypt/grok.env.age
    ];

    enable = mkOption {
      default = false;
      example = true;
      description = "Whether to install T3 Code.";
      type = types.bool;
    };

    package = mkOption {
      default = pkgs.t3code-desktop-bin;
      defaultText = literalExpression "pkgs.t3code-desktop-bin";
      description = "T3 Code CLI/server package providing bin/t3, independent of the desktop package.";
      type = types.package;
    };

    telemetry = mkOption {
      default = false;
      example = true;
      description = "Whether T3 Code sends anonymous usage data.";
      type = types.bool;
    };

    cli.enable = mkOption {
      default = !cfg.desktop.enable;
      defaultText = literalExpression "!config.modules.development.t3code.desktop.enable";
      description = "Whether to install t3 from the CLI package. With the desktop app enabled, the CLI defaults to the desktop package's t3 when available.";
      type = types.bool;
    };

    desktop = {
      settings = mkOption {
        default = { };
        type = json.type;
        description = "T3 desktop settings merged on activation; declared values override UI settings.";
      };

      package = mkOption {
        default = pkgs.t3code-desktop-bin;
        defaultText = literalExpression "pkgs.t3code-desktop-bin";
        description = "Desktop package providing bin/t3code-desktop and, on macOS, an app bundle.";
        type = types.package;
      };

      enable = mkOption {
        default = true;
        example = false;
        description = "Whether to install the desktop app. Pair with a server in the app.";
        type = types.bool;
      };
    };
  };

  config = mkIf cfg.enable {
    modules.development.t3code.settings = {
      enableProviderUpdateChecks = mkDefault false;
      promptSuggestionsEnabled = mkDefault false;
      worktreesDirectory = mkDefault config.modules.development.instructions.worktreesDirectory;
      defaultThreadEnvMode = mkDefault "local";
      branchNamingMode = mkDefault "custom";
      branchNameInstructions = mkDefault "Use `@kitten/` followed by semantic keyword (`fix/`, `refactor/`, `chore/`, etc), followed by short description or issue ID.";
      removeAgentCreditsOnMerge = mkDefault true;
      pullRequestMergeMethod = mkDefault "squash";
    };

    modules.development.t3code.desktop.settings = {
      localEnvironmentEnabled = mkDefault false;
    };

    home.packages = optional cfg.desktop.enable desktopPackage ++ optional cfg.cli.enable cliPackage;

    home.activation.t3codeSettings = mkIf (cfg.settings != { }) (hm.dag.entryAfter [ "writeBoundary" ] ''
      run ${configureSettings defaultBaseDir "settings.json" cfg.settings}
    '');
    home.activation.t3codeDesktopSettings = mkIf (cfg.desktop.enable && cfg.desktop.settings != { }) (hm.dag.entryAfter [ "writeBoundary" ] ''
      run ${configureSettings desktopBaseDir "desktop-settings.json" cfg.desktop.settings}
    '');
  };
}
