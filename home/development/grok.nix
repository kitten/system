{ lib, config, pkgs, ... }:

with lib;
let
  cfg = config.modules.development.grok;
  isAgent = config.modules.agent.enable or false;
  auth = import ../../lib/shell-env-wrapper.nix { inherit lib pkgs; };
  instructions = config.modules.development.instructions;
  worktreesDirectory = "${instructions.worktreesDirectory}/grok";
  toml = pkgs.formats.toml { };
  settings = recursiveUpdate ({
    cli.auto_update = false;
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
      subagent_bundle = false;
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
    enable = mkEnableOption "the grok CLI";
    package = mkPackageOption pkgs "grok-build" { };
    environmentFile = auth.environmentFileOptions ./encrypt/grok.env.age;
    settings = mkOption {
      type = toml.type;
      default = { };
      description = "Grok managed settings recursively merged with defaults. Public configuration only; use environmentFile for credentials.";
    };
  };

  config = mkIf cfg.enable {
    home.packages = [ (auth.wrap cfg.package (auth.runtimeFiles "${config.home.username}-grok" cfg.environmentFile config.age.secrets) [ "grok" "agent" ]) ];
    home.activation.grokDirectories = hm.dag.entryBetween [ "linkGeneration" ] [ "writeBoundary" ] ''
      run mkdir -p -- ${escapeShellArg worktreesDirectory}
    '';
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
