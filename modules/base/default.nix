{ ... }:

{
  imports = [
    ./nix-config.nix
    ./shell.nix
    ./linux.nix
    ./macos.nix
    ./macos-fseventsd.nix
    ./macos-vram.nix
    ./agenix.nix
    ./home.nix
  ];
}
