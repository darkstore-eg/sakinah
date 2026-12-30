# sakina_core

Pure-Dart domain primitives shared by every SAKINA app and package.
No Flutter, no platform services, no I/O.

- `Result<T>` — explicit success/failure return type for repositories.
- `Failure` — sealed domain error hierarchy; infrastructure errors are
  mapped to a `Failure` before crossing into the domain.

Keep this package small. Feature logic belongs in its own package;
only primitives used by more than one package belong here.
