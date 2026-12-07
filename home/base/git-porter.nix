{ config, options, lib, inputs, user, ... }:

let
  cfg = config.programs.git-porter;
  isAgent = config.modules.agent.enable or false;
in {
  imports = [ inputs.git-porter.homeManagerModules.default ];

  options.programs.git-porter.seedFile = lib.mkOption {
    type = lib.types.nullOr lib.types.path;
    default = null;
    description = "Agenix-encrypted stable Porter wrapped publication key for the operator account. Change only for explicit credential rotation.";
  };

  config = {
    xdg.dataFile = lib.mkIf (cfg.enable && !isAgent) {
      "git-porter/publication.pub".source = ./assets/git-porter/publication.pub;
      "git-porter/publication.source.pub".source = ./assets/git-porter/publication.source.pub;
    };

    programs.git-porter = {
      enable = lib.mkDefault (config.modules.git.enable && config.modules.development.instructions.enable);
      seedFile = lib.mkIf (!isAgent) ../development/encrypt/git-publication.age;
      sender.destination = "${user}@localhost";
      searchRoot = [ config.modules.git.directory ];
      receiver = {
        searchStrict = true;
        authorizedKeys = [
          "ecdsa-sha2-nistp384 AAAAE2VjZHNhLXNoYTItbmlzdHAzODQAAAAIbmlzdHAzODQAAABhBH84rPrzk7TnA6PnHofS5n+AxxSp/+UwWJhCnxz6T9uOae8DRmyvcLX2u7n31cA12e8LjTNBa+zU5a5w6ZqPMidUzaW+Wi6Xjlq/k6m4gwG3lmjCSD8G9v1DQOm+6eQf3g== phil+agent@kitten.sh"
        ];
        allowedPushPrefixes = [ "@kitten/" "@kitten-agent/" ];
        publishTo = [ "github.com" ];
      };
    };
  } // lib.optionalAttrs (options ? age.secrets) {
    age.secrets.git-porter-seed = lib.mkIf (cfg.enable && !isAgent && cfg.seedFile != null) {
      file = cfg.seedFile;
      path = "${config.xdg.dataHome}/git-porter/publication.wrapped";
      symlink = true;
      mode = "0400";
    };
  };
}
