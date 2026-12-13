{ lib, config, pkgs, helpers, ... }:

with lib;
let
  cfg = config.modules.fseventsdWatchdog;
  label = "sh.kitten.fseventsd-watchdog";
  interval = 5 * 60;
  timeout = "${pkgs.coreutils}/bin/timeout";

  watchdog = pkgs.writeShellScript "fseventsd-watchdog" ''
    set -eu
    export PATH=/usr/bin:/bin:/usr/sbin:/sbin LC_ALL=C
    if [ ! -d /var/db/${label} ]; then mkdir /var/db/${label}; fi
    cd /var/db/${label}

    # Identify the launchd job across samples, including PID reuse.
    daemon_identity() {
      id=$(launchctl print system/com.apple.fseventsd |
        awk '$1 == "pid" && $2 == "=" && $3 ~ /^[1-9][0-9]+$/ { print $3; exit }')
      [ -n "$id" ] || return 1
      ps -ww -p "$id" -o pid=,uid=,lstart=,comm= |
        awk '$2 == 0 && $NF == "/System/Library/Frameworks/CoreServices.framework/Versions/A/Frameworks/FSEvents.framework/Versions/A/Support/fseventsd" {
          print $1, $3, $4, $5, $6, $7
        }'
    }

    # Physical footprint includes compressed memory. Read only this process.
    measure() {
      report=$(footprint --noCategories -f bytes --pid "$pid")
      [[ "$report" =~ phys_footprint:[[:space:]]+([0-9]+)[[:space:]]+B ]]
      bytes=''${BASH_REMATCH[1]}
    }

    # An interrupted write must not leave an empty file for the next check.
    save() {
      echo "$2" > "$1.tmp"
      mv "$1.tmp" "$1"
    }

    identity=$(daemon_identity)
    [ -n "$identity" ] || exit 1
    pid=''${identity%% *}
    measure
    limit=$((2 * 1024 * 1024 * 1024))

    last=0
    pending=
    if [ -f restart ]; then read -r last pending < restart; fi
    if (( bytes <= limit )); then
      if [ -f high ]; then rm -f high; fi
      if [ -n "$pending" ] && [ "$pending" != "$identity" ]; then
        logger -t ${label} "Recovered with PID $pid ($bytes bytes)"
        save restart "$last"
      fi
      exit 0
    fi

    if [ "$pending" = "$identity" ]; then
      logger -t ${label} "Recovery unconfirmed for PID $pid ($bytes bytes)"
    fi

    # Require two adjacent high readings from the same daemon.
    now=$(date +%s)
    previous=0
    seen=
    if [ -f high ]; then read -r previous seen < high; fi
    save high "$now $identity"
    [ "$seen" = "$identity" ] || exit 0
    (( now - previous >= ${toString interval} - 60 && now - previous <= ${toString interval} + 60 )) || exit 0
    # Retry a failed TERM on the next check. Give a replacement 30 min.
    [ "$pending" = "$identity" ] || (( now - last >= 30 * 60 )) || exit 0

    # The warning is diagnostic only. Avoid scanning the log on healthy checks.
    echo "$report" > incident.txt
    ${timeout} -k 2 10 /usr/bin/log show --last 10m --style compact \
      --predicate "processID == $pid AND eventMessage CONTAINS 'event table has grown too large'" \
      >> incident.txt || logger -t ${label} "Log query failed for PID $pid"
    [ "$(daemon_identity)" = "$identity" ] || exit 0
    rm -f sample.txt
    ${timeout} -k 2 10 sample "$pid" 2 10 -file sample.txt || logger -t ${label} "Sampling PID $pid failed"

    # Diagnostics can take several seconds. Skip a recovered or replaced daemon.
    measure
    if (( bytes <= limit )); then rm -f high; exit 0; fi
    [ "$(daemon_identity)" = "$identity" ] || exit 0
    save restart "$now $identity"
    logger -t ${label} "Restarting PID $pid ($bytes bytes)"
    kill -TERM "$pid"
  '';
in helpers.darwinAttrs {
  options.modules.fseventsdWatchdog.enable = mkOption {
    type = types.bool;
    default = true;
    description = "Whether to restart the macOS filesystem event daemon after sustained memory growth.";
  };

  config = mkIf cfg.enable {
    launchd.daemons.fseventsd-watchdog = {
      command = "${timeout} -k 5 45 ${watchdog}";
      serviceConfig = {
        Label = label;
        RunAtLoad = true;
        StartInterval = interval;
        Umask = 63;
      };
    };
  };
}
