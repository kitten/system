{ lib, config, pkgs, ... }:

with lib;
let
  cfg = config.modules.development.antigravity;
  cli = import ./lib/agent-cli.nix { inherit lib config pkgs; };
  inherit (config.modules.development) t3code;
  isAgent = config.modules.agent.enable or false;
  json = pkgs.formats.json { };

  package = pkgs.symlinkJoin {
    name = "antigravity-cli-configured";
    paths = [ cfg.package ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      # T3 launches ACP with a private profile. Only ACP accepts this flag.
      wrapProgram "$out/bin/agy" --set AGY_CLI_DISABLE_AUTO_UPDATE true \
        --run 'if [ "$1" = acp ]; then shift; set -- acp --include-default-customizations=false "$@"; fi'
    '';
    meta = cfg.package.meta or { };
  };

  settings = recursiveUpdate ({
    editorMode = "vim";
    showTips = false;
    showFeedbackSurvey = false;
    useG1Credits = false;
  } // optionalAttrs isAgent {
    agentMode = "";
    enableTerminalSandbox = false;
  }) cfg.settings;
in {
  options.modules.development.antigravity = {
    enable = mkEnableOption "the Google Antigravity CLI";
    package = mkPackageOption pkgs "antigravity-cli" { };

    settings = mkOption {
      type = json.type;
      default = { };
      description = "Public standalone Antigravity CLI settings merged on activation. T3 uses a separate provider profile.";
    };
  };

  config = {
    home = mkIf cfg.enable {
      packages = [ package ];
      file.".gemini/AGENTS.md" = cli.instructionsFile;
      activation.antigravityCliConfig = cli.mergeJson {
        inherit settings;
        path = "${config.home.homeDirectory}/.gemini/antigravity-cli/settings.json";
        name = "antigravity-cli-settings.json";
      };
    };

    modules.development.t3code.settings.providerInstances.antigravity = mkIf t3code.enable {
      driver = "antigravity";
      enabled = mkDefault true;
      config.binaryPath = mkDefault "${package}/bin/agy";
    };
  };
}
