{ lib, config, pkgs, ... }:

with lib;
let
  cfg = config.modules.development.claude;
  cli = import ./lib/agent-cli.nix { inherit lib config pkgs; };
  inherit (config.modules.development) instructions js react-native;
  isAgent = config.modules.agent.enable or false;
  json = pkgs.formats.json { };

  settings = recursiveUpdate ({
    # Claude Desktop uses this setting for SSH sessions.
    worktree.location = "${instructions.worktreesDirectory}/claude";
    env = {
      DISABLE_UPDATES = "1";
      DISABLE_FEEDBACK_COMMAND = "1";
      DISABLE_ERROR_REPORTING = "1";
      CLAUDE_CODE_DISABLE_AUTO_MEMORY = "1";
      CLAUDE_CODE_DISABLE_TERMINAL_TITLE = "1";
      CLAUDE_CODE_ENABLE_PROMPT_SUGGESTION = "false";
    };
    autoUpdates = false;
    autoMemoryEnabled = false;
    disableClaudeAiConnectors = true;
    syncClaudeAiSkills = false;
    syncClaudeAiPlugins = false;
    disableBundledSkills = true;
    permissions.deny = [
      "Workflow"
      "Artifact"
      "ShareOnboardingGuide"
      "ScheduleWakeup"
    ];
    attribution = { commit = ""; pr = ""; };
    includeGitInstructions = false;
    fileCheckpointingEnabled = false;
    precomputeCompactionEnabled = false;
    spinnerTipsEnabled = false;
    awaySummaryEnabled = false;
    disableRemoteControl = false;
    feedbackSurveyRate = 0.0;
    editorMode = "vim";
    theme = "dark-ansi";
  } // optionalAttrs isAgent {
    sandbox.enabled = false;
  }) cfg.settings;
in {
  options.modules.development.claude = {
    enable = mkOption {
      default = js.enable || react-native.enable;
      example = true;
      description = "Whether to enable Claude Code configuration.";
      type = types.bool;
    };
    package = mkPackageOption pkgs "claude-code" { };
    extraPackages = cli.extraPackagesOption "Claude Code";
    environmentFile = cli.environmentFileOptions ./encrypt/claude.env.age;

    settings = mkOption {
      type = json.type;
      default = { };
      description = "Claude Code settings recursively merged with defaults. Public configuration only; use environmentFile for credentials.";
    };
  };

  config = mkIf cfg.enable {
    programs.claude-code = {
      enable = true;
      package = cli.wrapPackage "claude" (cfg // {
        extraWrapperArgs = [ "--add-flags" "--strict-mcp-config" ];
      });
      context = mkIf instructions.enable (mkBefore "@${config.modules.git.directory}/AGENTS.md\n");
      inherit settings;
    };

    home.activation.claudeCodeGlobalConfig = cli.mergeJson {
      path = "${config.home.sessionVariables.CLAUDE_CONFIG_DIR or config.home.homeDirectory}/.claude.json";
      name = "claude-code-global-config.json";
      settings.prStatusFooterEnabled = false;
    };
  };
}
