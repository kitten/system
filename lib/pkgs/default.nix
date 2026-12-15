self: super: {
  antigravity-cli = import ./antigravity-cli.nix super;
  codex = import ./codex.nix self super;
  t3code-desktop-bin = self.callPackage ./t3code-desktop-bin.nix { };
  t3code-server-bin = self.callPackage ./t3code-server-bin.nix { };
  git-ssh-access = self.callPackage ./git-ssh-access { };
  grok-build-unified = self.callPackage ./grok-build-unified.nix { };
  sf-pro = import ./sf-pro.nix super;
  sf-mono = import ./sf-mono.nix super;
  new-york = import ./new-york.nix super;

  fetchSteam = import ./fetch-steam.nix self super;
  mkSteamPackage = import ./mk-steam-package.nix self super;
  mkSteamWrapper = import ./mk-steam-wrapper.nix self super;
  systemd-transparent-udp-forwarderd = import ./systemd-transparent-udp-forwarderd.nix self super;
  force-bind = import ./force-bind-seccomp.nix self super;
  steamworks-sdk-redist = import ./steamworks-sdk-redist.nix self super;
  palworld-server = import ./palworld-server.nix self super;
}
