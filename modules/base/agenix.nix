{ config, lib, pkgs, helpers, utils, inputs, ... }:
let
  homes = lib.attrValues (lib.filterAttrs (_: home: home.age.enable) config.home-manager.users);
  userDirectory = "${config.age.secretsMountPoint}/users";
  lockdown = lib.concatMapStringsSep "\n" (id: let
    path = lib.escapeShellArg id;
  in ''
    if [ -f ${path} ]; then
      chown 0:0 ${path}
      chmod 0400 ${path}
    fi
  '') config.age.identityPaths;
  asUser = if helpers.isDarwin then "/usr/bin/sudo -n -H -u"
    else "${pkgs.util-linux}/bin/runuser -u";
  decrypt = home: lib.escapeShellArgs (
    if helpers.isDarwin then home.launchd.agents.activate-agenix.config.ProgramArguments
    else home.systemd.user.services.agenix.Service.ExecStart
  );
  usersScript = pkgs.writeShellScript "agenix-users" ''
    ${pkgs.coreutils}/bin/install -d -m 0711 ${lib.escapeShellArg userDirectory} || exit 1
    failed=0
    ${lib.concatMapStringsSep "\n" (home: let
      name = lib.escapeShellArg home.home.username;
    in ''
      if ! { ${pkgs.coreutils}/bin/install -d -m 0700 -o ${name} ${lib.escapeShellArg "${userDirectory}/${home.home.username}"} &&
        ${asUser} ${name} -- ${decrypt home}; }; then
        echo "agenix: user ${home.home.username} decryption failed" >&2
        failed=1
      fi
    '') homes}
    exit "$failed"
  '';
  darwinChain = pkgs.writeShellScript "agenix-chain" ''
    set -e
    ${lib.escapeShellArg config.launchd.daemons.activate-agenix.command}
    ${usersScript} || echo "agenix: user decryption failed; system secrets remain installed" >&2
    exit 0
  '';
in lib.mkMerge [
  {
    age.secrets = lib.listToAttrs (map (home: lib.nameValuePair "${home.home.username}-age-key" {
      file = ./encrypt + "/${home.home.username}-age-key.age";
      owner = home.home.username;
      mode = "0400";
    }) homes);

    home-manager.sharedModules = [({ config, osConfig, ... }: {
      imports = [ inputs.agenix.homeManagerModules.default ];
      age = {
        identityPaths = lib.mkForce (lib.optional config.age.enable
          osConfig.age.secrets."${config.home.username}-age-key".path);
        secretsDir = "${userDirectory}/${config.home.username}/secrets";
        secretsMountPoint = "${userDirectory}/${config.home.username}/generations";
      };
      # NOTE(@kitten): System agenix handles every user before login.
      launchd.agents.activate-agenix.enable = lib.mkForce false;
      systemd.user.services.agenix = lib.mkIf (helpers.isLinux && config.age.enable) {
        Install.WantedBy = lib.mkForce [ ];
      };
    })];
  }
  (helpers.darwinAttrs {
    assertions = [{
      assertion = lib.all (home: let
        args = home.launchd.agents.activate-agenix.config.ProgramArguments;
      in builtins.isList args && args != [ ]) homes;
      message = "agenix: expected Home Manager ProgramArguments for every enabled user.";
    }];
    system.activationScripts.preActivation.text = lib.mkAfter lockdown;
    # NOTE(@kitten): Wrap the generated command, not its explicitly exiting script.
    launchd.daemons.activate-agenix.serviceConfig = lib.mkIf (homes != [ ]) {
      ProgramArguments = lib.mkForce [
        "/bin/sh" "-c" "/bin/wait4path /nix/store && exec ${darwinChain}"
      ];
      StandardOutPath = "/var/log/agenix.log";
      StandardErrorPath = "/var/log/agenix.log";
    };
  })
  (helpers.linuxAttrs {
    assertions = [
      {
        assertion = !(config.systemd.sysusers.enable || (config.services.userborn.enable or false));
        message = "agenix: systemd.sysusers/userborn requires updating agenix-users unit dependencies.";
      }
      {
        assertion = lib.all (home: let
          exec = home.systemd.user.services.agenix.Service.ExecStart;
        in lib.length exec == 1 && builtins.match "/[^ \t\n]+" (builtins.head exec) != null) homes;
        message = "agenix: expected one bare executable Home Manager ExecStart path per user.";
      }
    ];
    system.activationScripts.agenixLockdown = {
      text = lockdown;
      deps = [ "specialfs" ];
    };
    system.activationScripts.agenixNewGeneration = lib.mkIf config.age.enable {
      deps = [ "agenixLockdown" ];
    };
    systemd.services.agenix-users = lib.mkIf (homes != [ ]) {
      wantedBy = [ "multi-user.target" ];
      after = [ "local-fs.target" ];
      before = [ "systemd-user-sessions.service" ]
        ++ map (home: "home-manager-${utils.escapeSystemdPath home.home.username}.service") homes;
      restartTriggers = map (home: config.age.secrets."${home.home.username}-age-key".file) homes;
      unitConfig.RequiresMountsFor = map (home: home.home.homeDirectory) homes;
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        ExecStart = usersScript;
      };
    };
  })
]
