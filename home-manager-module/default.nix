{
  config,
  lib,
  pkgs,
  ...
}:
{
  imports = [
    (import ./options.nix {
      lib = lib;
      pkgs = pkgs;
      easytierPackage = config.home-manager-easytier.package;
    })
  ];

  config = lib.mkIf config.home-manager-easytier.enable (
    import ./config.nix {
      config = config;
      lib = lib;
    }
  );
}
