{
  lib,
  pkgs,
  config,
}:
let
  cfg = config.home-manager-easytier;
in
{
  options.home-manager-easytier = {
    enable = lib.mkEnableOption "EasyTier instances";

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.easytier;
      description = ''
        The `easytier` package used to run EasyTier instances. It provides
        both `easytier-core` and `easytier-cli`.
      '';
    };

    installPackage = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Whether to add `package` to `home.packages`.
      '';
    };

    instances = lib.mkOption {
      type = lib.types.attrsOf (
        lib.types.submodule (
          { name, config, ... }:
          {
            options = {
              rpcPort = lib.mkOption {
                type = lib.types.port;
                description = ''
                  Port of the instance's local RPC portal. `easytier-core`
                  listens on `127.0.0.1:<rpcPort>`. This is required because
                  multiple instances are expected; each must use a distinct
                  port.
                '';
              };

              cliPackage = lib.mkOption {
                type = lib.types.nullOr lib.types.package;
                default =
                  pkgs.runCommand "easytier-cli-${name}"
                    {
                      nativeBuildInputs = [ pkgs.makeWrapper ];
                    }
                    ''
                      mkdir -p "$out/bin"
                      makeWrapper \
                        ${lib.getExe' cfg.package "easytier-cli"} \
                        "$out/bin/easytier-cli-${name}" \
                        --add-flags ${lib.escapeShellArg "--rpc-portal 127.0.0.1:${toString config.rpcPort}"}
                    '';
                description = ''
                  Package installed as `easytier-cli-<name>`. The default
                  wrapper targets this instance's RPC portal. Set to `null` to
                  not install a wrapper command for this instance.
                '';
              };

              extraArgs = lib.mkOption {
                type = lib.types.listOf lib.types.str;
                default = [ ];
                description = ''
                  Arguments appended to the `easytier-core` command line, for
                  example `-c` / `--config-server` / `--hostname`. Use
                  `"-c" "${./file.toml}"` so the file is copied into the Nix
                  store.
                '';
              };

              environmentFiles = lib.mkOption {
                type = lib.types.listOf lib.types.path;
                default = [ ];
                description = ''
                  Files containing environment variables passed to the service.
                  Every command-line argument of `easytier-core` has a
                  corresponding `ET_*` environment variable (for example
                  `ET_NETWORK_SECRET`). Useful for keeping secrets out of the
                  Nix store.
                '';
              };
            };
          }
        )
      );
      default = { };
      description = ''
        EasyTier instances. Each instance gets a
        `home-manager-easytier-<name>` systemd user service and an
        `easytier-cli-<name>` command bound to its RPC portal.
      '';
    };
  };
}
