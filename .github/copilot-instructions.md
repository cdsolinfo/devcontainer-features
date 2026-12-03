# Copilot instructions

This repository implements and publishes Dev Container Features. Each feature
belongs in `src/<feature>/` and includes `devcontainer-feature.json` and
`install.sh`. Follow the Dev Container Feature specification and existing
repository conventions when adding or modifying features.

## Credentials and secrets

- Never include credentials or secret values in Docker images, layers, image
  configuration, build history, or build caches, even temporarily. Deleting a
  secret in a later layer does not remove it from earlier layers.
- Do not pass credentials or secret values through Feature options, build
  arguments, build-time environment variables, generated installation files, or
  build logs. Feature options may contain non-secret references, not the
  referenced secret values.
- Make credentials available only at container runtime. Prefer read-only
  runtime mounts or another runtime secret mechanism, with the least access
  necessary. Do not copy runtime credentials into an image or print them in
  logs. Document the required setup and its security implications.
- Use only synthetic credentials in tests and examples. Add or update tests
  covering credential handling and relevant failure cases when changing it.

## Tests

- Every feature must have tests under `test/<feature>/`. Update the tests when
  behavior or options change; cover the default installation, relevant
  configuration and runtime behavior, and meaningful error cases.
- Follow the existing Dev Container CLI test conventions: `test.sh` for the
  default installation and `scenarios.json` with corresponding scripts for
  additional scenarios. Update the CI feature matrix when adding a feature.
- Run the relevant tests with `devcontainer features test -f <feature> .`,
  including any prerequisites documented for the feature.

## Documentation

- Keep each feature's usage documentation current: describe installation,
  options and defaults, prerequisites, runtime configuration, and security
  considerations, with a usable `devcontainer.json` example.
- Feature READMEs are generated from `devcontainer-feature.json` and
  `NOTES.md`; update those sources and keep `src/<feature>/README.md` in sync.
  Update the repository README when its feature overview or usage changes.
