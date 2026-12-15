{ lib, config, pkgs }:

with lib;
let
  env = import ../../../lib/shell-env-wrapper.nix { inherit lib pkgs; };
  json = pkgs.formats.json { };
in {
  inherit (env) environmentFileOptions;

  extraPackagesOption = name: mkOption {
    type = types.listOf types.package;
    default = [ pkgs.linn ];
    defaultText = literalExpression "[ pkgs.linn ]";
    description = "Packages added to ${name}'s PATH.";
  };

  wrapPackage = name: cfg: let
    files = env.runtimeFiles "${config.home.username}-${name}" cfg.environmentFile config.age.secrets;
    args = [ "--prefix" "PATH" ":" (makeBinPath cfg.extraPackages) ]
      ++ optionals (cfg ? environmentFile) (env.wrapperArgs files)
      ++ (cfg.extraWrapperArgs or [ ]);
  in env.wrapWithArgs cfg.package args [ name ];

  instructionsFile = mkIf config.modules.development.instructions.enable {
    source = config.lib.file.mkOutOfStoreSymlink "${config.modules.git.directory}/AGENTS.md";
  };

  mergeJson = { path, name, settings }:
    hm.dag.entryAfter [ "linkGeneration" ] (hm.generators.mkImpureConfigMerger {
      inherit pkgs path;
      format = "json";
      empty = "{}";
      jqOperation = "$dynamic * $static";
      mode = "600";
      staticSettings = json.generate name settings;
    });
}
