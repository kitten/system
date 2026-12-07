{ lib, ... }:

with lib; {
  options.modules.development = {
    enable = mkOption {
      default = false;
      example = true;
      description = "Whether to enable Development options.";
      type = types.bool;
    };
  };

  imports = [
    ./agenix.nix
    ./instructions.nix
    ./antigravity.nix
    ./claude.nix
    ./codex.nix
    ./cursor.nix
    ./grok.nix
    ./gh.nix
    ./js.nix
    ./react-native.nix
    ./terraform.nix
    ./zig.nix
    ./t3code.nix
  ];
}
