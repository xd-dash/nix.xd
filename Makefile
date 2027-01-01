# Generic Nix-Alpine orchestration; applications supply their own flakes and gates.
SHELL := /bin/bash
.DEFAULT_GOAL := help

PROVIDER ?= podman
MACHINE ?= podman-machine-default
SCOPE ?= nix-xd-arm
IMAGE ?= localhost/nix-xd:arm64
WORKSPACES ?= $(abspath $(CURDIR))
REPO ?=
BRANCH ?= main
BASE_BRANCH ?= main
CALVER ?=
BRANCH_PREFIX ?= cal/
REV ?=
VERSION ?= 0.$(shell date -u +%Y%m%d).0
SYNC_NAME ?= $(notdir $(REPO))_v$(VERSION)
CHECKOUT ?= $(SYNC_NAME)
FLAKE ?= .
TARGET ?=
MANIFEST ?= rokit.toml
ARGS ?=
CMD ?= nix --version
LOG_DIR ?= $(HOME)/.logs/nix.xd
ARTIFACT_DIR ?= $(HOME)/.cache/nix.xd/images
LOG_CMD = NIX_XD_LOG_DIR="$(LOG_DIR)" bash bin/nix-xd-log
ARCHIVE_NAME ?= $(notdir $(CHECKOUT))-oci-image.tar.gz
HASH := \#
PLAN_TARGET ?=
OS := $(shell uname -s)

TASK = NIX_XD_PROVIDER='$(PROVIDER)' NIX_XD_SCOPE='$(SCOPE)' NIX_XD_WORKSPACES='$(WORKSPACES)' NIX_XD_CHECKOUT='$(CHECKOUT)' NIX_XD_FLAKE='$(FLAKE)' NIX_XD_TARGET='$(TARGET)' NIX_XD_ARGS='$(ARGS)' NIX_XD_CMD='$(CMD)' bash bin/nix-xd-task

.PHONY: help refresh materialize bootstrap workspace-name calver-preview calver-cutover branch-and-sync plan image-build machine-start machine-stop start stop restart status logs shell exec ps inspect store-info sync clone stage show check build path-info run develop compose qualify qualify-process qualify-service qualify-composition qualify-plan check-static

help:
	@printf '%s\n' \
	  'make bootstrap PROVIDER=podman|container       Bootstrap ARM host (default podman)' \
	  'make image-build                            Build Nix-Alpine OCI image' \
	  'make sync REPO=owner/repo BRANCH=... [REV=sha] [SYNC_NAME=path]' \
	  'make branch-and-sync REPO=owner/repo CALVER=YYYYMMDD.0 [BASE_BRANCH=main]' \
	  'make stage CHECKOUT=path                     Stage committed checkout at /workspaces/path' \
	  'make show|check|build|path-info FLAKE=path TARGET=$(HASH)output' \
	  'make run FLAKE=path TARGET=\x23app ARGS="..."' \
	  'make compose|qualify|qualify-process|qualify-service|qualify-composition' \
	  'make qualify-plan FLAKE=path PLAN_TARGET=\x23app (application-owned plan)' \
	  'make start|stop|restart|status|logs|shell|exec|ps|inspect|store-info' \
	  'make check-static                            Host-independent static checks'

bootstrap:
	@$(LOG_CMD) nix-xd-bootstrap bash -c 'test "$(OS)" = Darwin || { echo "macOS bootstrap requires Darwin" >&2; exit 1; }; NIX_XD_PROVIDER="$(PROVIDER)" NIX_XD_MACHINE="$(MACHINE)" NIX_XD_SCOPE="$(SCOPE)" NIX_XD_IMAGE="$(IMAGE)" bash arm/bootstrap-macos.sh'

refresh:
	@test -z "$(git status --porcelain)" || { echo 'Working tree is dirty; commit or stash changes first' >&2; exit 2; }
	@git fetch origin --prune
	@git switch "$(BRANCH)"
	@git pull --ff-only origin "$(BRANCH)"

plan:
	@printf 'Host=%s Provider=%s Machine=%s Scope=%s Workspaces=%s Flake=%s%s\n' '$(OS)' '$(PROVIDER)' '$(MACHINE)' '$(SCOPE)' '$(WORKSPACES)' '$(FLAKE)' '$(TARGET)'

sync clone:
	@$(LOG_CMD) nix-xd-sync bash -c 'test -n "$(REPO)" || { echo "REPO=owner/repo required" >&2; exit 2; }; bash bin/nix-xd-sync "$(REPO)" "$(BRANCH)" "$(WORKSPACES)" "$(SYNC_NAME)" "$(REV)"'

branch-and-sync:
	@test -n "$(REPO)" || { echo 'REPO=owner/repo required' >&2; exit 2; }
	@test -n "$(CALVER)" || { echo 'CALVER required, for example CALVER=0.20261231.0' >&2; exit 2; }
	@branch="$(BRANCH_PREFIX)$(CALVER)"; \
	  name="$(if $(SYNC_NAME),$(SYNC_NAME),$(notdir $(REPO))_v$(CALVER))"; \
	  url="https://github.com/$(REPO).git"; \
	  git check-ref-format --branch "$$branch" >/dev/null || { echo "Invalid branch: $$branch" >&2; exit 2; }; \
	  if git ls-remote --exit-code --heads "$$url" "$$branch" >/dev/null 2>&1; then \
	    echo "Remote branch already exists: $$branch"; \
	  else \
	    tmp="$$(mktemp -d)"; \
	    trap 'rm -rf "$$tmp"' EXIT; \
	    git clone --branch "$(BASE_BRANCH)" --single-branch "$$url" "$$tmp/repo"; \
	    git -C "$$tmp/repo" switch -c "$$branch"; \
	    git -C "$$tmp/repo" push origin "$$branch"; \
	  fi; \
	  $(MAKE) --no-print-directory sync REPO="$(REPO)" BRANCH="$$branch" WORKSPACES="$(WORKSPACES)" SYNC_NAME="$$name" REV="$(REV)"

materialize:
	@test -n "$(TARGET)" || { echo "TARGET=#packages...rokit-base required" >&2; exit 2; }
	@$(LOG_CMD) nix-xd-materialize env NIX_XD_SCOPE="$(SCOPE)" NIX_XD_CHECKOUT="$(CHECKOUT)" NIX_XD_WORKSPACES="$(WORKSPACES)" NIX_XD_MANIFEST="$(MANIFEST)" NIX_XD_FLAKE="$(FLAKE)" NIX_XD_TARGET="$(TARGET)" NIX_XD_ARCHIVE="$(ARTIFACT_DIR)/$(ARCHIVE_NAME)" bash bin/nix-xd-materialize

load:
	@test -n "$(TARGET)" || { echo "TARGET=#packages... required" >&2; exit 2; }
	@$(LOG_CMD) nix-xd-load env NIX_XD_PROVIDER="$(PROVIDER)" NIX_XD_SCOPE="$(SCOPE)" NIX_XD_FLAKE="$(FLAKE)" NIX_XD_TARGET="$(TARGET)" NIX_XD_ARCHIVE_NAME="$(ARCHIVE_NAME)" bash bin/nix-xd-load

stage:
	@$(LOG_CMD) nix-xd-stage bash -c "$(TASK) stage"

show check build path-info run develop shell exec ps inspect store-info:
	@$(LOG_CMD) nix-xd-$@ bash -c "$(TASK) $@"

# Qualifiers call Nix app outputs owned by the selected checkout.
# No claimed success when the selected output or host capability is missing.
compose:
	@$(MAKE) --no-print-directory run FLAKE="$(FLAKE)" TARGET="$(if $(TARGET),$(TARGET),$(HASH)compose)" ARGS="$(ARGS)" PROVIDER="$(PROVIDER)" SCOPE="$(SCOPE)"

qualify:
	@$(MAKE) --no-print-directory run FLAKE="$(FLAKE)" TARGET="$(if $(TARGET),$(TARGET),$(HASH)qualify)" ARGS="$(ARGS)" PROVIDER="$(PROVIDER)" SCOPE="$(SCOPE)"

qualify-process:
	@$(MAKE) --no-print-directory run FLAKE="$(FLAKE)" TARGET="$(if $(TARGET),$(TARGET),$(HASH)qualify-process)" ARGS="$(ARGS)" PROVIDER="$(PROVIDER)" SCOPE="$(SCOPE)"

qualify-service:
	@$(MAKE) --no-print-directory run FLAKE="$(FLAKE)" TARGET="$(if $(TARGET),$(TARGET),$(HASH)qualify-service)" ARGS="$(ARGS)" PROVIDER="$(PROVIDER)" SCOPE="$(SCOPE)"

qualify-composition:
	@$(MAKE) --no-print-directory run FLAKE="$(FLAKE)" TARGET="$(if $(TARGET),$(TARGET),$(HASH)qualify-composition)" ARGS="$(ARGS)" PROVIDER="$(PROVIDER)" SCOPE="$(SCOPE)"

qualify-plan:
	@test -n "$(PLAN_TARGET)" || { echo "PLAN_TARGET=#app required; no generic host runner assumed" >&2; exit 2; }
	@$(MAKE) --no-print-directory run FLAKE="$(FLAKE)" TARGET="$(PLAN_TARGET)" ARGS="$(ARGS)" PROVIDER="$(PROVIDER)" SCOPE="$(SCOPE)"

ifeq ($(PROVIDER),podman)
ifeq ($(OS),Darwin)
machine-start:
	@state="$$(podman machine inspect "$(MACHINE)" --format '{{.State}}')"; \
	  if [[ "$$state" != running ]]; then podman machine start "$(MACHINE)"; fi
machine-stop:
	@$(LOG_CMD) nix-xd-machine-stop podman machine stop "$(MACHINE)"
start: machine-start
	@$(LOG_CMD) nix-xd-start podman machine ssh "$(MACHINE)" systemctl --user start "$(SCOPE).service"
stop:
	@$(LOG_CMD) nix-xd-stop podman machine ssh "$(MACHINE)" systemctl --user stop "$(SCOPE).service"
restart:
	@$(LOG_CMD) nix-xd-restart podman machine ssh "$(MACHINE)" systemctl --user restart "$(SCOPE).service"
status:
	@podman machine list
	@podman machine ssh "$(MACHINE)" systemctl --user --no-pager status "$(SCOPE).service"
logs:
	@podman machine ssh "$(MACHINE)" journalctl --user --no-pager -u "$(SCOPE).service" -n 100
else
machine-start machine-stop:
	@echo 'Not needed on native Linux'
start:
	@systemctl --user start "$(SCOPE).service"
stop:
	@systemctl --user stop "$(SCOPE).service"
restart:
	@systemctl --user restart "$(SCOPE).service"
status:
	@systemctl --user --no-pager status "$(SCOPE).service"
logs:
	@journalctl --user --no-pager -u "$(SCOPE).service" -n 100
endif
image-build: machine-start
	@$(LOG_CMD) nix-xd-image-build podman build --platform linux/arm64 -t "$(IMAGE)" ./arm
else ifeq ($(PROVIDER),container)
ifeq ($(OS),Darwin)
APPLE = NIX_XD_SCOPE="$(SCOPE)" NIX_XD_IMAGE="$(IMAGE)" bash bin/nix-xd-container
machine-start machine-stop start stop restart status logs:
	@$(APPLE) $@
image-build:
	@$(APPLE) build
else
$(error PROVIDER=container requires macOS)
endif
else
$(error Unknown PROVIDER=$(PROVIDER))
endif

check-static:
	@bash -n arm/bootstrap-macos.sh arm/bootstrap-podman.sh arm/bootstrap-container.sh bin/nix-xd-container bin/nix-xd-task bin/nix-xd-sync
	@$(MAKE) --no-print-directory -n PROVIDER=podman OS=Linux plan sync stage build show qualify-process >/dev/null
	@$(MAKE) --no-print-directory -n PROVIDER=container OS=Darwin plan bootstrap stage build show qualify-composition >/dev/null
	@echo 'Static command checks passed; no ARM runtime executed.'
