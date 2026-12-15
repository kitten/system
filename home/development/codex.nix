{ lib, config, pkgs, ... }:

with lib;
let
  cfg = config.modules.development.codex;
  cli = import ./lib/agent-cli.nix { inherit lib config pkgs; };
  inherit (config.modules.development) instructions js react-native;
  isAgent = config.modules.agent.enable or false;
  toml = pkgs.formats.toml { };

  settings = recursiveUpdate ({
    analytics.enabled = false;
    feedback.enabled = false;
    check_for_update_on_startup = false;
    history.persistence = "none";
    desktop."git-worktree-root" = "${instructions.worktreesDirectory}/codex";
    skills.bundled.enabled = false;
    features = {
      # Preserve the nixpkgs default with the upstream release binaries.
      daemon_auto_start = false;
      external_agent_memory_import = false;
      memories = false;
      apps = false;
      plugins = false;
      remote_plugin = false;
    };
    memories = {
      generate_memories = false;
      use_memories = false;
    };
  } // optionalAttrs isAgent {
    sandbox_mode = "danger-full-access";
  }) cfg.settings;
in {
  options.modules.development.codex = {
    enable = mkOption {
      default = js.enable || react-native.enable;
      example = true;
      description = "Whether to enable Codex configuration.";
      type = types.bool;
    };
    package = mkPackageOption pkgs "codex" { };
    extraPackages = cli.extraPackagesOption "Codex";

    settings = mkOption {
      type = toml.type;
      default = { };
      description = "Codex settings recursively merged with defaults. Public configuration only; credentials belong in runtime files.";
    };
  };

  config = mkIf cfg.enable {
    programs.codex = {
      enable = true;
      package = cli.wrapPackage "codex" cfg;
      mutableSettings = true;
      inherit settings;
    };

    home.file.".codex/AGENTS.md" = cli.instructionsFile;
  };
}
