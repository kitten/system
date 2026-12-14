{ lib, pkgs, config, ... }:

with lib;
let
  cfg = config.modules.development.antigravity;
  isAgent = config.modules.agent.enable or false;
  instructions = config.modules.development.instructions;
  json = pkgs.formats.json { };
  settings = recursiveUpdate ({
    editorMode = "vim";
    showTips = false;
    showFeedbackSurvey = false;
    useG1Credits = false;
  } // optionalAttrs isAgent {
    agentMode = "";
    enableTerminalSandbox = false;
  }) cfg.settings;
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

  config = mkMerge [
    (mkIf cfg.enable {
      home.packages = [ package ];
      home.file.".gemini/AGENTS.md" = mkIf instructions.enable {
        source = config.lib.file.mkOutOfStoreSymlink "${config.modules.git.directory}/AGENTS.md";
      };

      home.activation.antigravityCliConfig =
        hm.dag.entryAfter [ "linkGeneration" ] (hm.generators.mkImpureConfigMerger {
          inherit pkgs;
          format = "json";
          empty = "{}";
          jqOperation = "$dynamic * $static";
          mode = "600";
          path = "${config.home.homeDirectory}/.gemini/antigravity-cli/settings.json";
          staticSettings = json.generate "antigravity-cli-settings.json" settings;
        });
    })
    (mkIf config.modules.development.t3code.enable {
      modules.development.t3code.settings.providerInstances.antigravity = {
        driver = "antigravity";
        enabled = mkDefault true;
        config.binaryPath = mkDefault "${package}/bin/agy";
      };
    })
  ];
}
