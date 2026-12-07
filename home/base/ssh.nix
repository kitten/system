{ config, ... }:

{
  programs.ssh = {
    enable = true;
    enableDefaultConfig = false;
    settings."*" = {
      ForwardAgent = false;
      AddKeysToAgent = "no";
      HashKnownHosts = false;
      UserKnownHostsFile = "~/.ssh/known_hosts";
      ControlMaster = "auto";
      ControlPath = "${config.xdg.cacheHome}/ssh-master-%C";
      ControlPersist = "5m";

      KexAlgorithms = "-diffie-hellman-*,ecdh-sha2-nistp256";
      Ciphers = "-aes128-ctr,aes192-ctr,aes256-ctr";
      MACs = "-hmac-sha1*,umac-64*,hmac-sha2-256,hmac-sha2-512,umac-128@openssh.com";
      ServerAliveInterval = 60;
      ServerAliveCountMax = 5;
      IPQoS = "none";
      SetEnv.TERM = "xterm";
    };
  };
}
