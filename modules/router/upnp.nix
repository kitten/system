{ lib, config, ... }:

with lib;
let
  cfg = config.modules.router;
  extern = cfg.interfaces.external;
  intern = cfg.interfaces.internal;
in {
  options.modules.router = {
    upnp = {
      enable = mkOption {
        default = false;
        description = "Whether to enable UPNP";
        type = types.bool;
      };
    };
  };

  config = mkIf (cfg.upnp.enable && intern != null) {
    services.miniupnpd = {
      enable = true;
      upnp = true;
      internalIPs = if intern != null then [ intern.name ] else [];
      externalInterface = extern.name;
      appendConfig = ''
        ${optionalString cfg.nftables.enable "upnp_table_name=filter"}
        secure_mode=yes
        presentation_url=
        notify_interval=60
        clean_ruleset_threshold=1
        clean_ruleset_interval=600
        uuid=78b8b903-83c1-4036-8fcd-f64aee25baca
        allow 1024-65535 ${intern.cidr} 1024-65535
        deny 0-65535 0.0.0.0/0 0-65535
      '';
    };

    systemd.services.miniupnpd = {
      after = optionals cfg.nftables.enable [ "nftables.service" ];
      wants = optionals cfg.nftables.enable [ "nftables.service" ];
      serviceConfig = {
        CapabilityBoundingSet = [ "CAP_NET_ADMIN" "CAP_NET_RAW" ];
        NoNewPrivileges = true;
        ProtectSystem = "strict";
        ReadWritePaths = [ "/run" ];
        ProtectHome = true;
        PrivateTmp = true;
        PrivateDevices = true;
        ProtectKernelTunables = true;
        ProtectKernelModules = true;
        ProtectKernelLogs = true;
        ProtectControlGroups = true;
        ProtectClock = true;
        ProtectHostname = true;
        LockPersonality = true;
        MemoryDenyWriteExecute = true;
        RestrictNamespaces = true;
        RestrictRealtime = true;
        RestrictSUIDSGID = true;
        RestrictAddressFamilies = [ "AF_INET" "AF_INET6" "AF_NETLINK" "AF_UNIX" ];
        SystemCallArchitectures = "native";
        SystemCallFilter = [ "@system-service" "~@privileged" "~@resources" ];
      };
    };
  };
}
