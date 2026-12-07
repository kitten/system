{ lib, config, hostname, helpers, pkgs, inputs, ... }:

with lib;
let
  cfg = config.modules.server;

  # wrapProgram emits a shell script but nixpkgs refuses a capability wrapper whose target is not an ELF.
  knotPackage = inputs.tangled.packages.${pkgs.stdenv.hostPlatform.system}.knot.override {
    makeWrapper = pkgs.makeBinaryWrapper;
  };
in helpers.linuxAttrs {
  options.modules.server.tangled = {
    enable = mkOption {
      default = false;
      example = true;
      description = "Whether to enable Tangled Knot.";
      type = types.bool;
    };

    owner = mkOption {
      default = "did:plc:726afsuwa5x6qaytybar3bfs";
      type = types.str;
    };

    hostname = mkOption {
      default = "knot.kitten.sh";
      type = types.str;
    };
  };

  config = let
    knot = config.services.tangled.knot;
  in mkIf (cfg.enable && cfg.tangled.enable) {
    modules.server = {
      sshd.allowUsers = [ knot.gitUser ];
      backup.paths.tangled = {
        path = knot.stateDir;
        sqlite = "knotserver.db";
        exclude = [ "motd" ".*/**" ".*" ];
      };
    };

    services = {
      tangled.knot = {
        enable = true;
        openFirewall = true;
        package = knotPackage;
        server = {
          hostname = cfg.tangled.hostname;
          owner = cfg.tangled.owner;
          secureMode = true;
        };
      };
    };

    programs.git = {
      enable = true;
      config = {
        gpg.program = "${pkgs.gnupg}/bin/gpg";
        transfer.fsckObjects = true;
        receive = {
          advertisePushOptions = true;
          denyFastForwards = false;
          denyDeleteCurrent = true;
          fsckObjects = true;
          autogc = true;
          maxInputSize = "500m";
        };
        protocol.version = 2;
        uploadpack = {
          allowFilter = true;
          allowReachableSHA1InWant = true;
          keepAlive = 5;
        };
        core = {
          bigFileThreshold = "50m";
          commitGraph = true;
          multiPackIndex = true;
          packedGitLimit = "256m";
          packedGitWindowSize = "1m";
          deltaBaseCacheLimit = "96m";
        };
        pack = {
          threads = 0;
          windowMemory = "256m";
          window = 25;
        };
        gc = {
          bigPackThreshold = "512m";
          writeCommitGraph = true;
        };
        repack.writeBitmaps = true;
        include.path = config.age.secrets."gitconfig.private".path;
      };
    };

    systemd.services.knot.serviceConfig = {
      MemoryMax = "8G";
      MemoryHigh = "6G";
      CPUWeight = 80;
      TasksMax = 128;
    };

    systemd.services.tangled-motd = {
      description = "Update Tangled MOTD";
      serviceConfig = {
        Type = "oneshot";
        User = knot.gitUser;
        ExecStart = pkgs.writeShellScript "tangled-motd" ''
          ${pkgs.fortune-kind}/bin/fortune-kind > "${knot.stateDir}/motd"
        '';
      };
    };

    systemd.timers.tangled-motd = {
      wantedBy = [ "timers.target" ];
      timerConfig = {
        OnCalendar = "hourly";
        Persistent = true;
      };
    };

    age.secrets."gitconfig.private" = {
      symlink = false;
      path = "/etc/gitconfig.private";
      file = ./encrypt/gitconfig.age;
      owner = knot.gitUser;
      group = knot.gitUser;
      # Included from system-wide /etc/gitconfig; git exits 128 on unreadable includes,
      # and knot secureMode runs git subprocesses as virtual UIDs outside the git group.
      mode = "0444";
    };
  };
}
