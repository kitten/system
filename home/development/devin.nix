{ lib, config, pkgs, ... }:

with lib;
let
  cfg = config.modules.development.devin;
  cli = import ./lib/agent-cli.nix { inherit lib config pkgs; };
  inherit (config.modules.development) t3code;
  json = pkgs.formats.json { };

  # The wrapper has only one output, but Devin ships its man pages separately.
  package = (cli.wrapPackage "devin" cfg).overrideAttrs (old: {
    paths = old.paths ++ optional (cfg.package ? man) cfg.package.man;
    meta = removeAttrs old.meta [ "outputsToInstall" ];
  });

  settings = recursiveUpdate {
    attribution = false;
    auto_update = false;
    process_model = "in-process";
    show_hints = false;
    theme_mode = "terminal-dark";

    read_config_from = {
      agents_standard = true;
      codex = false;
      claude = false;
      cursor = false;
      windsurf = false;
      copilot = false;
      kiro = false;
      opencode = false;
      zed = false;
      cloud = false;
    };
  } cfg.settings;
in {
  options.modules.development.devin = {
    enable = mkEnableOption "Devin CLI";
    package = mkPackageOption pkgs "devin-cli" { };
    extraPackages = cli.extraPackagesOption "Devin CLI";
    environmentFile = cli.environmentFileOptions ./encrypt/devin.env.age;

    settings = mkOption {
      type = json.type;
      default = { };
      description = "Public Devin CLI settings merged on activation. Use environmentFile for credentials.";
    };
  };

  config = mkIf cfg.enable {
    home.packages = [ package ];
    xdg.configFile."devin/AGENTS.md" = cli.instructionsFile;
    home.activation.devinCliConfig = cli.mergeJson {
      inherit settings;
      path = "${config.xdg.configHome}/devin/config.json";
      name = "devin-settings.json";
    };

    modules.development.t3code.settings.providerInstances.devin = mkIf t3code.enable {
      driver = "acpRegistry";
      displayName = "Devin";
      enabled = mkDefault true;
      config = {
        source = "registry";
        agentId = "devin";
        commandPath = "${package}/bin/devin";
      };
    };
  };
}
