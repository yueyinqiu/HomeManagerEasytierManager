{
  description = "Home Manager module for managing EasyTier instances";

  outputs =
    { self }:
    {
      homeManagerModules =
        let
          module =
            {
              config,
              lib,
              pkgs,
              ...
            }:
            (import ./home-manager-module) {
              config = config;
              lib = lib;
              pkgs = pkgs;
            };
        in
        {
          default = module;
          home-manager-easytier = module;
        };
    };
}
