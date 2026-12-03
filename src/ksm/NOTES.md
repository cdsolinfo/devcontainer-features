Add this mount to your `devcontainer.json` to expose the host's
`${localEnv:HOME}/.keeper` directory read-only at `/mnt/keeper`:

```json
"mounts": [
    "source=${localEnv:HOME}/.keeper,target=/mnt/keeper,type=bind,readonly"
]
```

The Feature metadata schema does not support read-only mounts, so the mount must
be declared in the consuming configuration. Create `~/.keeper/ksm-config.json` before starting the container and
ensure it is readable by the container user (on Linux, user IDs may need to match).

The configuration file holds one Keeper application configuration, either as JSON or as
base64-encoded JSON; the format is detected from the content, not from the file name.
Export it from an existing KSM CLI profile:

```sh
ksm profile export --file-format json --plain > ~/.keeper/ksm-config.json   # JSON
ksm profile export --file-format json > ~/.keeper/ksm-config.json           # base64
```

To keep the file elsewhere, set the `configFile` option to its path inside the
container and mount it there:

```json
"features": {
    "ghcr.io/cdsolinfo/devcontainer-features/ksm:3": {
        "configFile": "/opt/keeper/config.b64"
    }
},
"mounts": [
    "source=${localEnv:HOME}/secrets/ksm-config.b64,target=/opt/keeper/config.b64,type=bind,readonly"
]
```

The `KSM_CONFIG_FILE` environment variable, when set, overrides the `configFile` option at run time.

`install.sh` replaces `ksm` with a wrapper that reads the configuration file on each call and
passes it to the CLI in memory, and generates `entry-point.sh`, which checks access at container startup
(warning if unreadable) and then executes the container command.
No Keeper credentials are read or stored during the image build. Optional `secrets`
mappings are still initialized in login shells.

`keeper.ini` is no longer read by default and `KSM_INI_FILE` is no longer set: export your profile
to a configuration file as shown above. Remove the former `config` option and any `KSM_CONFIG`
forwarding from existing devcontainer configurations; an explicitly set `KSM_CONFIG` takes
precedence over the configuration file. Only use the mount with trusted containers.
