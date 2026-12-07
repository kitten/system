{ lib, config, pkgs, ... }:

with lib;
let
  auth = import ../../lib/shell-env-wrapper.nix { inherit lib pkgs; };
  environmentSecrets = concatLists (mapAttrsToList (name: cfg:
    imap0 (index: file: nameValuePair
      (auth.secretName "${config.home.username}-${name}" index) {
        inherit file;
      }
    ) cfg.environmentFile.path
  ) (filterAttrs (_: cfg:
    isAttrs cfg && cfg ? environmentFile && cfg.enable && cfg.environmentFile.enable
  ) config.modules.development));
in {
  age.secrets = listToAttrs environmentSecrets;
}
