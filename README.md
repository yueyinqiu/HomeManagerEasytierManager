# HomeManagerEasytier

Home Manager module for managing [EasyTier](https://github.com/EasyTier/EasyTier)
instances.

Each declared instance gets an `easytier-<name>` systemd
user service running `easytier-core`, a private state directory, a local RPC
portal, and an `easytier-cli-<name>` command bound to that portal.

The module only adds what it needs to know:

- `rpcPort` → `--rpc-portal 127.0.0.1:<port>`
- state directory → `--state-dir ~/.local/state/easytier/easytier-<name>`
- `extraArgs` → everything else (`-c`, `-w`, `--hostname`, ...)
- `environmentFiles` → `ET_*` environment variables, useful for secrets

## Usage

```nix
{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    home-manager.url = "github:nix-community/home-manager";
    home-manager-easytier.url = "github:yueyinqiu/HomeManagerEasytier";
  };

  outputs = { nixpkgs, home-manager, home-manager-easytier, ... }:
    let
      system = "x86_64-linux";
    in
    {
      homeConfigurations.alice = home-manager.lib.homeManagerConfiguration {
        pkgs = nixpkgs.legacyPackages.${system};
        modules = [
          home-manager-easytier.homeManagerModules.home-manager-easytier
          {
            home.username = "alice";
            home.homeDirectory = "/home/alice";
            home.stateVersion = "26.05";

            home-manager-easytier = {
              enable = true;
              installPackage = true;
              instances.example = {
                rpcPort = 15888;
                extraArgs = [ "-c" "${./easytier.toml}" ];
              };
            };
          }
        ];
      };
    };
}
```

## Options

| Name | Type | Default | Description |
| --- | --- | --- | --- |
| `enable` | bool | `false` | Whether to enable the module |
| `package` | package | `pkgs.easytier` | Package providing `easytier-core` and `easytier-cli` |
| `installPackage` | bool | `false` | Whether to add `package` to `home.packages` |
| `instances` | attrsOf submodule | `{ }` | EasyTier instances to manage |

Instance names must match `[A-Za-z0-9_][A-Za-z0-9_.-]*` because the name is
used as a systemd unit name, as the `easytier-cli-<name>` command name, and as
a state subdirectory.

Each `instances.<name>` accepts:

| Name | Type | Default | Description |
| --- | --- | --- | --- |
| `rpcPort` | port | (required) | Local RPC portal port, listened on `127.0.0.1`; also the default for `easytier-cli-<name>` |
| `cliPackage` | package or null | built-in wrapper | Package installed as this instance's `easytier-cli-<name>`; `null` disables it |
| `extraArgs` | list of str | `[ ]` | Additional `easytier-core` command-line arguments |
| `environmentFiles` | list of path | `[ ]` | Environment files passed to the systemd service |

The module does not set EasyTier's network instance name. `name` is only used
for the systemd service, the state directory, and the `easytier-cli-<name>`
wrapper. Set `instance_name` in the TOML or in `extraArgs` if you need one.

## Configuration

### Local configuration file

```nix
instances.example = {
  rpcPort = 15888;
  extraArgs = [ "-c" "${./easytier.toml}" ];
};
```

```toml
# easytier.toml
instance_name = "example"
ipv4 = "10.126.127.1/24"
listeners = []

[network_identity]
network_name = "my-network"

[[peer]]
uri = "tcp://public.easytier.cn:11010"

[flags]
no_tun = true
```

Use `"${./file.toml}"` (not `./file.toml`) so the file is copied into the Nix
store.

### Multiple configuration files

`-c` can be repeated. EasyTier runs each file as a separate network instance in
the same process; they are not merged:

```nix
instances.example = {
  rpcPort = 15888;
  extraArgs = [
    "-c" "${./easytier-a.toml}"
    "-c" "${./easytier-b.toml}"
  ];
};
```

Both instances share one RPC portal. Set different `instance_name` and listener
ports in each TOML.

### Config server

A config server is passed with `-w` / `--config-server`:

```nix
instances.example = {
  rpcPort = 15888;
  extraArgs = [
    "-w"
    "udp://example.com:22020/my-token"
    "--hostname"
    "alice"
  ];
};
```

EasyTier supports only one config server per `easytier-core` process. If you
need multiple, declare multiple `instances` (each becomes its own service).
`-w` can be combined with `-c`; EasyTier then runs the config-server client and
the local network instances at the same time.

The config-server token is part of the `-w` URL. To keep it out of the Nix
store, do not put `-w` in `extraArgs`; use an environment file instead:

```sh
# example.env
ET_CONFIG_SERVER=udp://example.com:22020/my-secret-token
ET_HOSTNAME=alice
```

```nix
instances.example = {
  rpcPort = 15888;
  environmentFiles = [ "/home/alice/.config/easytier/example.env" ];
};
```

Other useful `ET_*` variables in config-server mode include
`ET_MACHINE_ID`, `ET_STATE_DIR`, and `ET_SECURE_MODE`.

#### Config-server parameters

Only `-w <url>/<token>` is required:

| Parameter | Module handling |
| --- | --- |
| `-w <url>/<token>` | `extraArgs`, or `ET_CONFIG_SERVER` in `environmentFiles` |
| `--rpc-portal` | Automatic from `rpcPort` |
| `--state-dir` | Automatic; only used in this mode |
| `--hostname` | Optional; `extraArgs` or `ET_HOSTNAME` |
| `--machine-id` | Optional; `extraArgs` or `ET_MACHINE_ID` |
| `--secure-mode` | Optional and server-dependent; `extraArgs` or `ET_SECURE_MODE` |
| `-c <file>` | Optional; can be combined with the config server |

## Directories

Each service runs a generated wrapper script that creates the state directory,
changes into it, and execs `easytier-core`:

```sh
mkdir -p <stateDirectory>
cd <stateDirectory>
exec easytier-core --rpc-portal 127.0.0.1:<rpcPort> --state-dir <stateDirectory> <extraArgs...>
```

The state directory is `${config.xdg.stateHome}/easytier/easytier-<name>` (usually
`~/.local/state/easytier/easytier-<name>`), and it is also passed as
`--state-dir`. EasyTier only uses it in config-server mode, for the machine ID;
in normal `-c` mode it has no effect. The working directory matters for
relative paths in the EasyTier configuration: for example `[file_logger]` with
no `dir` defaults to `.`, which would otherwise write `easytier.log` into your
home directory. If `--state-dir` is not given, EasyTier defaults to
`$XDG_DATA_HOME/easytier` or `~/.local/share/easytier`.

The module deliberately does not use systemd's `StateDirectory=`: its directory
creation is turned into a compatibility symlink when the state directory is
missing while a directory of the same name exists under `~/.config`, which is
exactly where users keep their environment files.

### Running without root

Home Manager services run as the user, so they cannot create a TUN device
without extra privileges. Unless you arrange capabilities yourself, use
`flags.no_tun = true` in the TOML (or `"--no-tun"` in `extraArgs`) and use
EasyTier as a relay/subnet-proxy node. Several instances on the same host also
need distinct listener ports and distinct `rpcPort`s.

### Secrets

Configuration files copied into the Nix store are world-readable. Do not put
`network_secret` in them. Provide it at runtime through an environment file
instead:

```nix
instances.example.environmentFiles = [
  "/home/alice/.config/easytier-example/env"
];
```

with `env` containing `ET_NETWORK_SECRET=...`. Note that EasyTier only merges `ET_*`
overrides into configuration files in some cases (for example a single
explicit `-c` file); with multiple config files the secret must be available to
each instance by other means.

## Managing instances

By default the module generates one command per instance:

```
easytier-cli-<name>
```

It always calls `easytier-cli --rpc-portal 127.0.0.1:<rpcPort>`, fixed to the
instance's RPC portal. Do not pass `-p` / `--rpc-portal` yourself; doing so
would duplicate the option and fail. Use a custom `cliPackage` if you need a
different command.

```console
$ easytier-cli-example peer
```

Each instance has its own `cliPackage`, which is a package. The default is a
wrapper targeting that instance's RPC portal. Override it per instance to
change the command, or set it to `null` to skip that instance's wrapper:

```nix
instances.example.cliPackage = null;
```

```nix
instances.example.cliPackage = pkgs.writeShellApplication {
  name = "et-example";
  text = ''exec ${pkgs.easytier}/bin/easytier-cli -p 127.0.0.1:15888 "$@"'';
};
```

```console
$ easytier-cli-example peer
$ easytier-cli-example route
$ easytier-cli-example node
$ easytier-cli-example --help
```

If a service runs multiple network instances via multiple `-c` files, they
share the same RPC portal; select one with `easytier-cli`'s own
`--instance-name`:

```console
$ easytier-cli-example --instance-name other peer
```

Service management uses `systemctl` / `journalctl`:

```console
$ systemctl --user status easytier-example
$ systemctl --user restart easytier-example
$ journalctl --user -u easytier-example
```

---

All documentation and `description` fields in this repository are AI-generated.
