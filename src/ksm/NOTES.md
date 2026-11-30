Add this mount to your `devcontainer.json` to expose the host's
`${localEnv:HOME}/.keeper` directory read-only at `/mnt/keeper`:

```json
"mounts": [
    "source=${localEnv:HOME}/.keeper,target=/mnt/keeper,type=bind,readonly"
]
```

The Feature metadata schema does not support read-only mounts, so the mount must
be declared in the consuming configuration. Create `~/.keeper/keeper.ini` before starting the container and
ensure it is readable by the container user (on Linux, user IDs may need to match).
`KSM_INI_FILE` points to the mounted file; KSM uses its active profile.

`install.sh` generates `entry-point.sh`, which checks access at container startup
(warning if unreadable) and then executes the container command.
No Keeper credentials are read or stored during the image build. Optional `secrets`
mappings are still initialized in login shells.

Remove the former `config` option and any `KSM_CONFIG` forwarding from existing
devcontainer configurations. Only use the mount with trusted containers.
