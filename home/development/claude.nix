{ lib, config, pkgs, ... }:

with lib;
let
  cfg = config.modules.development;
  isAgent = config.modules.agent.enable or false;
  json = pkgs.formats.json { };
  auth = import ../../lib/shell-env-wrapper.nix { inherit lib pkgs; };
in {
  options.modules.development.claude = {
    environmentFile = auth.environmentFileOptions ./encrypt/claude.env.age;

    enable = mkOption {
      default = cfg.js.enable || cfg.react-native.enable;
      example = true;
      description = "Whether to enable Claude Code configuration.";
      type = types.bool;
    };

    package = mkOption {
      default = pkgs.claude-code;
      description = "Claude Code CLI package.";
      type = types.package;
    };

    extraPackages = mkOption {
      type = types.listOf types.package;
      default = [ pkgs.linn ];
      defaultText = literalExpression "[ pkgs.linn ]";
      description = "Packages added to Claude Code's PATH.";
    };

    settings = mkOption {
      type = json.type;
      default = { };
      description = "Claude Code settings recursively merged with defaults. Public configuration only; use environmentFile for credentials.";
    };
  };

  config = mkIf cfg.claude.enable {
    home.activation.claudeCodeGlobalConfig = hm.dag.entryAfter [ "linkGeneration" ] (
      hm.generators.mkImpureConfigMerger {
        inherit pkgs;
        format = "json";
        empty = "{}";
        jqOperation = "$dynamic * $static";
        mode = "600";
        path = "${config.home.sessionVariables.CLAUDE_CONFIG_DIR or config.home.homeDirectory}/.claude.json";
        staticSettings = json.generate "claude-code-global-config.json" {
          prStatusFooterEnabled = false;
        };
      }
    );

    programs.claude-code = {
      enable = true;
      package = auth.wrapWithArgs cfg.claude.package (
        [ "--prefix" "PATH" ":" (makeBinPath cfg.claude.extraPackages) ]
        ++ auth.wrapperArgs (auth.runtimeFiles "${config.home.username}-claude" cfg.claude.environmentFile config.age.secrets)
      ) [ "claude" ];
      context = mkIf cfg.instructions.enable (mkBefore "@${config.modules.git.directory}/AGENTS.md\n");
      settings = recursiveUpdate ({
        # Claude Desktop uses this setting for SSH sessions.
        worktree.location = "${cfg.instructions.worktreesDirectory}/claude";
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
      }) cfg.claude.settings;
    };
  };
}
