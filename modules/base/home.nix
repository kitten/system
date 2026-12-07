{ ... }:

{
  home-manager.sharedModules = [{
    manual.manpages.enable = false;
    xdg.enable = true;
    home = {
      stateVersion = "25.05";
      enableNixpkgsReleaseCheck = false;
    };
  }];
}
