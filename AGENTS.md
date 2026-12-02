# nix.xd — binding contributor and agent policy

**MANDATORY before code changes:** Read [docs/CANONICAL-ARCHITECTURE.md](docs/CANONICAL-ARCHITECTURE.md), then [docs/architecture-v20261115.md](docs/architecture-v20261115.md). The canonical document takes precedence for new work; older docs explain transitional state only. Do not treat an existing legacy caller as an approved design example.

For cross-repository qualification, merge or teardown also read Agni's `local/fatline/qualification/POST-QUALIFICATION-CLEANUP.md`. Legacy inventories may only shrink; tests must never require deleted adapters to reappear. Remove only resources created by the identified run.

## Nonnegotiable boundaries

- macOS may bootstrap Podman Machine and scoped host resources, but after bootstrap the **Nix-Alpine owner is the execution authority**. Host Make targets are thin selectors and transports.
- nix.xd implements generic rootless Podman/provider lifecycle, committed immutable staging, Nix store domains, grants, pinned flake execution, generic guest SSH transport and evidence. **No Agni/Fatline/Shoal/Farcaster/Probot placement, policy, service lifecycle or qualification acceptance logic.**
- Agni owns VM/Quadlet topology, activation, service ACLs and application admission. Smoke owns reusable Go composition, GHXD device auth, credentials/source generations and generic qualification tools. Application repositories own execution semantics.
- **DO NOT ADD:** `project-host-run` callers, host-actions, recurring host Podman application workflows, `PROVIDER=container` canonical fallback, application-specific nix.xd targets, or copied legacy Shoal helpers. `mk/legacy-host-actions.mk`, `mk/legacy-shoal.mk` and the application-specific Fatline/Shoal modules have been deleted; their restoration is prohibited.
- New user entrypoints must compose `make run FLAKE=... TARGET=...`, `make project-run` or `make guest-app`, with source locks and no business logic in Make.
- No moving branch HEAD execution. CalVer branch = workspace, **full SHA = runtime identity**; immutable committed checkout required.
- One Nix store writer; readonly readers. Secrets in explicitly granted runtime volumes, not `/nix/store`; rootless UID/SELinux access, no broad Podman socket or privileged shortcuts. State in `~/.local/state/nix-xd`; logs in `~/.local/nix.xd/logs`.
- GHXD native grants deliberately expand access to the trusted Nix-Alpine owner. Do not run old host writer concurrently. Do not mark migrated until mount/auth-refresh/source-sync/negative-case/teardown live evidence exists.
- Mac/CoreOS sandbox is disposable; avoid new failover, rolling migration, compatibility retention or production rollback engineering.
- **Static markers are not runtime pass evidence.** Preserve actual exit code, stderr/stdout, revision, cleanup and negative tests. Previous passing gate remains evidence only for unchanged scope.

## Required checks

Before and after changing execution authority, run `make architecture-check`. On the same pinned local checkouts run `make architecture-audit AGNI_DIR=/path/to/agni SMOKE_DIR=/path/to/smoke`, then `make check-static`. If the change affects mounts, credentials or guests, run the associated **live** gate on the target environment before saying it passed. Do not suppress failing checks or rewrite tests to force a PASS.

When a request contradicts this design, explain the conflict and implement the canonical path, not the outdated pattern. Update the normative document and its guard in the same change if the design itself deliberately changes.


## Qualification boundary and current ladder (v20261202)

The qualification layers are intentionally separate:

1. Smoke qualifies application behavior and Logmash observation without CoreOS.
2. nix.xd/Nix-Alpine qualifies generic staging, stores, grants, flake execution and transport.
3. Agni qualifies Butane, Quadlet and systemd rendering, including dependency ordering, without implying guest boot.
4. Agni may run an explicit CoreOS VM qualification through the generic nix.xd QEMU and guest-transport primitives.
5. Huram composes the selected exact-SHA gates and records evidence.

Do not add Fatline, Redis, Logma, Skymill, nginx or Squid policy to this repository. The Makefile may select a caller-owned flake and qualification target, but it must remain application-blind.

Nix-Alpine is the execution substrate, not the application orchestrator. Its current toolbox action may use Docker internally to build/load the toolbox image; this is an implementation exception. Podman remains the canonical runtime and image loader for disposable application qualifications.

Static systemd/Quadlet output is not evidence of CoreOS boot. A CoreOS result requires observed guest boot, systemd state, service readiness, restart behavior and cleanup from the selected VM.

The following are deprecated migration surfaces and may only shrink: project-host-run, host-action dispatch, application-specific Make targets, copied Fatline/Shoal modules and legacy ARM rebootstrap aliases. New work must use run, project-run, guest-app or caller-owned flake qualification selectors.
