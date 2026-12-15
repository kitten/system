{ lib, config, pkgs, ... }:

with lib;
let
  cfg = config.modules.development.grok;
  isAgent = config.modules.agent.enable or false;
  auth = import ../../lib/shell-env-wrapper.nix { inherit lib pkgs; };
  instructions = config.modules.development.instructions;
  envFiles = auth.runtimeFiles "${config.home.username}-grok" cfg.environmentFile config.age.secrets;
  wrapperArgs = [ "--prefix" "PATH" ":" (makeBinPath cfg.extraPackages) ]
    ++ auth.wrapperArgs envFiles;
  inherit (instructions) worktreesDirectory;
  json = pkgs.formats.json { };
  toml = pkgs.formats.toml { };
  settings = recursiveUpdate ({
    cli.auto_update = false;
    keys.vim = "all";
    ui.prompt_suggestions = false;
    memory.enabled = false;
    memory_v2.enabled = false;
    compat = {
      claude = {
        agents = false;
        hooks = false;
        mcps = false;
        rules = false;
        skills = false;
        sessions = false;
      };
      cursor = {
        agents = false;
        hooks = false;
        mcps = false;
        rules = false;
        skills = false;
        sessions = false;
      };
      codex = {
        agents = false;
        hooks = false;
        mcps = false;
        rules = false;
        skills = false;
        sessions = false;
      };
    };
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
    extraPackages = mkOption {
      type = types.listOf types.package;
      default = [ pkgs.linn ];
      defaultText = literalExpression "[ pkgs.linn ]";
      description = "Packages added to the Grok Build CLI's PATH.";
    };
    environmentFile = auth.environmentFileOptions ./encrypt/grok.env.age;
    settings = mkOption {
      type = toml.type;
      default = { };
      description = "Grok managed settings recursively merged with defaults. Public configuration only; use environmentFile for credentials.";
    };
  };

  config = mkIf cfg.enable {
    home.packages = [
      # Both aliases are relative symlinks, so they also use this wrapper.
      (auth.wrapWithArgs cfg.package wrapperArgs [ "grok" ])
    ];
    home.activation.grokDirectories = hm.dag.entryBetween [ "linkGeneration" ] [ "writeBoundary" ] ''
      run mkdir -p -- ${escapeShellArg worktreesDirectory}
    '';
    # T3's bundled Cursor SDK reads attribution from the user CLI settings.
    home.activation.cursorCliConfig = hm.dag.entryAfter [ "linkGeneration" ] (hm.generators.mkImpureConfigMerger {
      inherit pkgs;
      format = "json";
      empty = "{}";
      jqOperation = "$dynamic * $static";
      mode = "600";
      path = "${config.xdg.configHome}/cursor/cli-config.json";
      staticSettings = json.generate "cursor-cli-config.json" {
        version = 1;
        attribution = {
          attributeCommitsToAgent = false;
          attributePRsToAgent = false;
        };
      };
    });
    home.file = {
      ".grok/AGENTS.md" = mkIf instructions.enable {
        source = config.lib.file.mkOutOfStoreSymlink "${config.modules.git.directory}/AGENTS.md";
      };
      ".grok/managed_config.toml".source = toml.generate "grok-managed-config.toml" settings;
      ".grok/worktrees".source = config.lib.file.mkOutOfStoreSymlink worktreesDirectory;
    };
    assertions = [{
      assertion = !instructions.enable || stringLength instructions.text <= 10000;
      message = "Grok truncates instructions at 10,000 characters; shorten the shared instructions or this account's extra text.";
    }];
  };
}
