{ lib, config, pkgs, ... }:

with lib;
let
  cfg = config.modules.development.grok;
  cli = import ./lib/agent-cli.nix { inherit lib config pkgs; };
  inherit (config.modules.development) instructions;
  inherit (instructions) worktreesDirectory;
  isAgent = config.modules.agent.enable or false;
  toml = pkgs.formats.toml { };

  settings = recursiveUpdate ({
    cli.auto_update = false;
    keys.vim = "all";
    models.allowed_models = [ "grok-*" "composer-*" ];
    ui.prompt_suggestions = false;
    memory.enabled = false;
    memory_v2.enabled = false;
    compat = genAttrs [ "claude" "cursor" "codex" ] (_: {
      agents = false;
      hooks = false;
      mcps = false;
      rules = false;
      skills = false;
      sessions = false;
    });
    features = {
      telemetry = false;
      feedback = false;
      daemon_feedback_drafts = false;
      auto_wake = false;
      model_list_refresh = false;
      subagent_bundle = false;
      session_recap = false;
      session_search = false;
      title_refresh = false;
      turn_summary = false;
      codebase_indexing = false;
    };
  } // optionalAttrs isAgent {
    sandbox.profile = "off";
  }) cfg.settings;
in {
  options.modules.development.grok = {
    enable = mkEnableOption "the unified Grok Build CLI";
    package = mkPackageOption pkgs "grok-build-unified" { };
    extraPackages = cli.extraPackagesOption "the Grok Build CLI";
    environmentFile = cli.environmentFileOptions ./encrypt/grok.env.age;

    settings = mkOption {
      type = toml.type;
      default = { };
      description = "Grok managed settings recursively merged with defaults. Public configuration only; use environmentFile for credentials.";
    };
  };

  config = mkIf cfg.enable {
    home.packages = [
      # Both aliases are relative symlinks, so they also use this wrapper.
      (cli.wrapPackage "grok" cfg)
    ];
    home.activation.grokDirectories = hm.dag.entryBetween [ "linkGeneration" ] [ "writeBoundary" ] ''
      run mkdir -p -- ${escapeShellArg worktreesDirectory}
    '';

    # T3's bundled Cursor SDK reads attribution from the user CLI settings.
    home.activation.cursorCliConfig = cli.mergeJson {
      path = "${config.xdg.configHome}/cursor/cli-config.json";
      name = "cursor-cli-config.json";
      settings = {
        version = 1;
        attribution = {
          attributeCommitsToAgent = false;
          attributePRsToAgent = false;
        };
      };
    };

    home.file = {
      ".grok/AGENTS.md" = cli.instructionsFile;
      ".grok/managed_config.toml".source = toml.generate "grok-managed-config.toml" settings;
      ".grok/worktrees".source = config.lib.file.mkOutOfStoreSymlink worktreesDirectory;
    };

    assertions = [{
      assertion = !instructions.enable || stringLength instructions.text <= 10000;
      message = "Grok truncates instructions at 10,000 characters; shorten the shared instructions or this account's extra text.";
    }];
  };
}
