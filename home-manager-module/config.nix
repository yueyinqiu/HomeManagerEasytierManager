{
  config,
  lib,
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
    lib.concatMap (item: lib.optional (item.cliPackage != null) item.cliPackage) (
      lib.attrValues cfg.instances
    )
    ++ lib.optionals cfg.installPackage [ cfg.package ];

  systemd.user.services = lib.mapAttrs' (
    name: item:
    let
      stateDirectory = "easytier/easytier-${name}";
    in
    lib.nameValuePair "home-manager-easytier-${name}" {
      Unit = {
        Description = "home-manager-easytier Service ${name}";
      };
      Install.WantedBy = [ "default.target" ];
      Service = {
        ExecStart = ''
          ${
            lib.hm.strings.escapeSystemdExecArgs [
              (lib.getExe' cfg.package "easytier-core")
              "--rpc-portal"
              "127.0.0.1:${toString item.rpcPort}"
            ]
          } --state-dir %S/${stateDirectory} ${lib.hm.strings.escapeSystemdExecArgs item.extraArgs}
        '';
        EnvironmentFile = item.environmentFiles;
        StateDirectory = stateDirectory;
        WorkingDirectory = "%S/${stateDirectory}";

        Restart = lib.mkDefault "on-failure";
        PrivateTmp = lib.mkDefault true;
      };
    }
  ) cfg.instances;
}
