{ lib, config, pkgs, ... }:

with lib;
let
  inherit (config.modules.development) devin instructions t3code;
  env = import ../../lib/shell-env-wrapper.nix { inherit lib pkgs; };
  envFiles = env.runtimeFiles "${config.home.username}-devin" devin.environmentFile config.age.secrets;
  wrapperArgs = [ "--prefix" "PATH" ":" (makeBinPath devin.extraPackages) ]
    ++ env.wrapperArgs envFiles;
  # The wrapper has one output. Include Devin's separate manual pages in it.
  package = (env.wrapWithArgs devin.package wrapperArgs [ "devin" ]).overrideAttrs (old: {
    paths = old.paths ++ optional (devin.package ? man) devin.package.man;
    meta = removeAttrs old.meta [ "outputsToInstall" ];
  });
  json = pkgs.formats.json { };
  settings = recursiveUpdate {
    attribution = false;
    auto_update = false;
    process_model = "in-process";
    show_hints = false;
    theme_mode = "terminal-dark";

    # Keep standard project instructions and skip cross-provider imports.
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
  } devin.settings;
in {
  options.modules.development.devin = {
    enable = mkEnableOption "Devin CLI";
    package = mkPackageOption pkgs "devin-cli" { };
    extraPackages = mkOption {
      type = types.listOf types.package;
      default = [ pkgs.linn ];
      defaultText = literalExpression "[ pkgs.linn ]";
      description = "Packages added to Devin CLI's PATH.";
    };
    environmentFile = env.environmentFileOptions ./encrypt/devin.env.age;
    settings = mkOption {
      type = json.type;
      default = { };
      description = "Public Devin CLI settings merged on activation. Use environmentFile for credentials.";
    };
  };

  config = mkIf devin.enable {
    home.packages = [ package ];
    xdg.configFile."devin/AGENTS.md" = mkIf instructions.enable {
      source = config.lib.file.mkOutOfStoreSymlink "${config.modules.git.directory}/AGENTS.md";
    };
    home.activation.devinCliConfig =
      hm.dag.entryAfter [ "linkGeneration" ] (hm.generators.mkImpureConfigMerger {
        inherit pkgs;
        format = "json";
        empty = "{}";
        jqOperation = "$dynamic * $static";
        mode = "600";
        path = "${config.xdg.configHome}/devin/config.json";
        staticSettings = json.generate "devin-settings.json" settings;
      });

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
