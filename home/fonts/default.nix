{ config, osConfig ? {}, lib, helpers, ... }:

with lib;
let
  cfg = config.modules.fonts;
  fontsPath = if helpers.isDarwin then "${config.home.homeDirectory}/Library/Fonts" else "${config.xdg.dataHome}/fonts";
  fontTempFiles = mapAttrsToList (_: secret: "${secret.path}.tmp") (
    filterAttrs (_: secret: secret.enable && !secret.symlink && dirOf secret.path == fontsPath) config.age.secrets
  );
in {
  options.modules.fonts = {
    enable = mkOption {
      default = !(osConfig.modules.router.enable or false);
      description = "Whether to enable fonts options.";
      type = types.bool;
    };
  };

  config = mkIf cfg.enable {
    fonts.fontconfig.enable = true;

    # An interrupted agenix run can leave a read-only temp file that blocks every retry.
    launchd.agents.activate-agenix.config.ProgramArguments = helpers.mkIfDarwin (mkBefore (optionals (fontTempFiles != [ ]) [
      "/bin/sh"
      "-ec"
      ''
        /bin/rm -f -- ${escapeShellArgs fontTempFiles}
        exec "$@"
      ''
      "agenix-font-cleanup"
    ]));

    age.secrets."DankMono-Regular.otf" = {
      symlink = false;
      file = ./encrypt/DankMono-Regular.otf.age;
      path = "${fontsPath}/DankMono-Regular.otf";
      mode = "755";
    };

    age.secrets."DankMono-Italic.otf" = {
      symlink = false;
      file = ./encrypt/DankMono-Italic.otf.age;
      path = "${fontsPath}/DankMono-Italic.otf";
      mode = "755";
    };

    age.secrets."DankMono-Bold.otf" = {
      symlink = false;
      file = ./encrypt/DankMono-Bold.otf.age;
      path = "${fontsPath}/DankMono-Bold.otf";
      mode = "755";
    };

    age.secrets."codicon.otf" = {
      symlink = false;
      file = ./encrypt/codicon.otf.age;
      path = "${fontsPath}/codicon.otf";
      mode = "755";
    };

    age.secrets."faicon.ttf" = {
      symlink = false;
      file = ./encrypt/faicon.ttf.age;
      path = "${fontsPath}/faicon.ttf";
      mode = "755";
    };
  };
}
