super:
let
  inherit (super) lib;
  version = "1.5.31";
  upstreamVersion = super.antigravity-cli.version;
  release = "https://storage.googleapis.com/antigravity-public/antigravity-cli/${version}-5473535217500160";

  artifact = path: hash: {
    url = "${release}/${path}";
    inherit hash;
  };

  warnIfOutdated = lib.warnIf
    (!(lib.versionOlder upstreamVersion version))
    ("nixpkgs Antigravity CLI ${upstreamVersion} has reached local version ${version}. "
      + "Review lib/pkgs/antigravity-cli.nix.");
in
warnIfOutdated (super.antigravity-cli.overrideAttrs (previousAttrs: {
  passthru = previousAttrs.passthru // {
    sources = {
      inherit version;
      platforms = {
        aarch64-darwin.libSystem = artifact "darwin-arm/cli_mac_arm64.tar.gz"
          "sha512-7ZQj2XdjA1tRJMX1kHGXY14NN4QCiccc7eiVJ7TCFGbYLPuh9XbYfOJzoRwBL02bfYH3n1VSJIVOdasO6Dv7ag==";
        aarch64-linux = {
          glibc = artifact "linux-arm/cli_linux_arm64.tar.gz"
            "sha512-cpSX81V7AaUGY1aPDI97fp10e6GLp4m3cAn9j5UUvdBNLNYRx7fX3bazbT2UzOXHv2AUtDrS5DwswUWoAkqNKQ==";
          musl = artifact "linux-arm-musl/cli_linux_arm64_musl.tar.gz"
            "sha512-pAbKg9ifllFmv8OFwRIqUO2ZCerhdgLBLM0SyKfy0zlXqWdtQkCtB25NPfZlDSnM2lNsiYyhV76FRvFgXAWxKQ==";
        };
        x86_64-linux = {
          glibc = artifact "linux-x64/cli_linux_x64.tar.gz"
            "sha512-PGVb/HI+e/Ra0MrMFSakFBQoM3T/tbtfDgs/ydUpmLYnOd2h3HCLDpW5H+dvYDvjx29hDK8lbAUBuYTROQOJrQ==";
          musl = artifact "linux-x64-musl/cli_linux_x64_musl.tar.gz"
            "sha512-Z6Ihq9gBBhOsNaCagMVIbHUeZbRtaannHN2cjK0/uVCQvlk7lGsRMr5FzoRGwUR2f2jrjKzEXvn/0ZhUanLZ+g==";
        };
      };
    };
  };
}))
