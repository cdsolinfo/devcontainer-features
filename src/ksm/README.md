
# Keeper Secrets Manager (KSM) (ksm)

Installs the Keeper Secrets Manager CLI (ksm) and reads ~/.keeper/keeper.ini through a read-only runtime mount.

## Example Usage

```json
"features": {
    "ghcr.io/cdsolinfo/devcontainer-features/ksm:1": {}
}
```

## Options

| Options Id | Description | Type | Default Value |
|-----|-----|-----|-----|
| version | Select the version of KSM CLI to install. Use 'latest' for the most recent version. | string | latest |
| secrets | JSON object mapping environment variable names to Keeper secret references. Format: {ENV_VAR_NAME: keeper/uid/field}. Example: {JASYPT_ENCRYPTOR_PASSWORD: keeper/K9mZx8yW7vU6tS5rQ4pO3n/password} | string | - |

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


---

_Note: This file was auto-generated from the [devcontainer-feature.json](https://github.com/cdsolinfo/devcontainer-features/blob/main/src/ksm/devcontainer-feature.json).  Add additional notes to a `NOTES.md`._
