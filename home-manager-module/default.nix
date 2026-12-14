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
      config = config;
    })
  ];

  config = lib.mkIf config.home-manager-easytier.enable (
    import ./config.nix {
      config = config;
      lib = lib;
      pkgs = pkgs;
    }
  );
}
