{
  config,
  lib,
  pkgs,
}:

let
  cfg = config.home-manager-easytier;
in
{
  assertions = lib.mapAttrsToList (name: _: {
    assertion = builtins.match "[A-Za-z0-9_][A-Za-z0-9_.-]*" name != null;
    message = ''
      home-manager-easytier: invalid instance name '${name}'.
      Instance names must match [A-Za-z0-9_][A-Za-z0-9_.-]* because the name
      is used as a systemd unit name, as a command name (easytier-cli-<name>),
      and as a state subdirectory.
    '';
  }) cfg.instances;

  home.packages =
    lib.concatMap (
      item: lib.optional (item.cliPackage != null) item.cliPackage
    ) (lib.attrValues cfg.instances)
    ++ lib.optionals cfg.installPackage [ cfg.package ];

  systemd.user.services = lib.mapAttrs' (
    name: item:
    let
      stateDirectory = "${config.xdg.stateHome}/easytier/easytier-${name}";

      args = [
        (lib.getExe' cfg.package "easytier-core")
        "--rpc-portal"
        "127.0.0.1:${toString item.rpcPort}"
        "--state-dir"
        stateDirectory
      ] ++ item.extraArgs;

      runner = pkgs.writeShellApplication {
        name = "easytier-${name}-run";
        text = ''
          mkdir -p ${lib.escapeShellArg stateDirectory}
          cd ${lib.escapeShellArg stateDirectory}
          exec ${lib.escapeShellArgs args}
        '';
      };
    in
    lib.nameValuePair "easytier-${name}" {
      Unit = {
        Description = "EasyTier Daemon - ${name}";
      };
      Install.WantedBy = [ "default.target" ];
      Service = {
        ExecStart = "${lib.getExe' runner "easytier-${name}-run"}";
        Restart = lib.mkDefault "on-failure";
        EnvironmentFile = item.environmentFiles;
        PrivateTmp = lib.mkDefault true;
      };
    }
  ) cfg.instances;
}
