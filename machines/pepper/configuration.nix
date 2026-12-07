{ config, user, ... }:

{
  imports = [
    ./hardware.nix
  ];

  age.secrets."user-password".file = ./encrypt/user-password.age;

  users.users."${user}" = {
    isNormalUser = true;
    extraGroups = [ "wheel" "networkmanager" ];
    hashedPasswordFile = config.age.secrets."user-password".path;
  };

  modules = {
    desktop = {
      enable = true;
    };
    server = {
      enable = true;
      sshd.enable = true;
      tailscale.enable = true;
    };
    apps = {
      enable = true;
      games.enable = true;
    };
  };

  system.stateVersion = "24.11";
}
