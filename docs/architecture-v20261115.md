# nix.xd execution authority — v20261115

Status: **canonical execution contract** for the consolidation candidate. This is
a zero-version CalVer interface: removed compatibility surfaces are not retained.

## Ownership

- **macOS host**: one-time provisioning of Podman Machine, executable runtime,
  narrowly scoped mounts, and communication credentials; explicit uninstallation.
  No recurring application service construction from macOS.
- **nix.xd**: provider adapter, owner container lifecycle, immutable checkout
  staging, Nix store/domain grants, generic flake execution, guest SSH transport,
  generic evidence and teardown. No Fatline, Probot, Shoal, Farcaster or
  application topology in the *canonical* API.
- **Agni**: CoreOS topology, VM/Quadlet/service composition, systemd ownership,
  guest plans, application mounts, activation guards and acceptance decisions.
- **Smoke**: Go tool composition, GHXD credential and source operations,
  reusable executable qualification primitives, exact SHA evidence.
- **Application**: application behavior, library dependencies, integration and
  effect semantics.

An operation's owner is the repository that defines its policy and pass/fail
contract, not the repository that provides its process transport.

## Canonical operator path

`macOS Make -> nix.xd generic provider/transport -> Nix-Alpine pinned flake
-> Smoke executable / Agni composition -> guest transport -> CoreOS`.

After bootstrap, use `make stage` solely to import a **committed immutable
checkout** from the host; `make run FLAKE=... TARGET=#...` for Linux Nix
applications; `make guest-app` for immutable package `guest.sh`; and
`make project-run` when a project supplies a generic Nix runtime launcher.
`run` must not silently rewrite `ARGS`, perform source sync, or assume an
application-specific provider.

`guest-app` is a generic SSH stream from the staged Nix artifact. It does not
own CoreOS status checks or know application role names. The guest accepts only
the exact project revision and caller-provided arguments. Agni constructs
credentials and application guards in its own candidate, never in the Nix store.

## Removed interfaces

Application host-actions are prohibited. `project-host-run`, the macOS
application dispatcher, Smoke's host GHXD adapter, and application-specific
Fatline/Shoal nix.xd modules have been deleted. Do not restore them as
compatibility paths. Host Git archive staging remains a generic bootstrap
source-import mechanism until an explicitly selected source authority replaces
it; it must not acquire application semantics.

## Filesystems and credentials

- One authorized writer per Nix store domain. Read-only Nix store mounts for
  guest readers; VM-local writable state belongs to VM-local volumes.
- User namespaces, UID/GID and SELinux grants are enforced by provider/OS
  primitives; never use a blanket privileged container.
- Application and credential state belong to named Podman volumes/9P grants;
  store paths are immutable artifacts, never a secret store.
- No private key, GitHub token or ephemeral credential is stored in Nix
  derivation inputs/outputs, build logs, or git.
- Persistent host-owned paths: `~/.local/state/nix-xd/`; logs:
  `~/.local/nix.xd/logs/`. Application evidence is grouped per invocation.
- Sandbox teardown is a first-class operation. No production-oriented
  failover, migration rollback or generation retention requirement for a
  destroyable macOS qualification environment.

## Qualification discipline

Source-locked revision -> static contract -> build -> isolated live process
-> native guest generator/systemd -> activation decision.

Each gate MUST have an exact source pin, one named result marker, a meaningful
negative test, side-effect scope, and cleanup/result evidence. Structural
validation supersedes grepping incidental JSON/key formatting or duplicated
code text. Errors must retain stdout **and** stderr. A marker is not a passed
gate unless the operation ran and its exit code is zero.

A previously passed gate is not rerun unless its interface/fixture or accepted
goal changed. Stop at a failing gate, fix its owner, and preserve earlier
evidence.

## Consolidation acceptance

Static architecture checks prove ownership boundaries only. Native GHXD is
accepted only after the Smoke-owned live qualifier runs through the generic
nix.xd grants on an authorized disposable Nix-Alpine owner. The live gate must
prove grant ownership, existing SOPS+age credential use and refresh, exact-SHA
source synchronization and idempotence, malformed-manifest and wrong-SHA
refusal, single-writer exclusion, clean output, and scoped teardown. Grant
isolation and owner teardown remain nix.xd responsibilities; GHXD credential
and source semantics remain Smoke responsibilities.

Before changes touching this contract, run `make architecture-check` and the
repository's normal static checks.

## Native GHXD grants

The generic grant example `examples/ghxd-native-grants.json` declares the
three volumes selected by the GHXD workload: secret, home and workspaces. nix.xd
validates and mounts those grants but does not interpret GitHub credentials or
source manifests. Smoke's pinned `#ghxd-native` and
`#ghxd-native-qualify` applications own those semantics. A running owner does
not inherit newly declared grants; bootstrap a disposable owner with the
selected manifest and verify the grants before dispatch. Never supply a broad
Podman socket.
