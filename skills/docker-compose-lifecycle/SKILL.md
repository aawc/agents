---
name: docker-compose-lifecycle
description: Manage Docker Compose services through their full lifecycle (inspect, validate, build, up, recreate, logs, down) without configuration drift. Use whenever starting, stopping, rebuilding, debugging, or changing a compose-based stack, editing compose.yml/.env, adding a service or port/volume, or when containers behave differently from the compose file.
---

# Docker Compose Lifecycle

Prevent the drift class of bugs: the running containers, the compose file,
and the operator's mental model quietly disagreeing with each other.

## When to use

- Starting, stopping, rebuilding, or recreating any Compose stack
- Editing `compose.yml` / `docker-compose.yml`, `.env`, or service definitions
- Adding/removing a service, port mapping, volume, network, or dependency
- Symptoms: stale code served, port already in use, "I changed the config but
  nothing happened", orphaned containers, mystery containers not in the file

## Principles

1. **The compose file + `.env` are the only source of truth.** Never `docker
   run` a sidecar next to Compose, never edit a running container, never rely
   on state that exists only in a container or in your shell history.
2. **Inspect before you change.** Know what is actually running before acting.
3. **Validate before you apply.** `docker compose config` renders the merged
   result — read it; it catches interpolation and merge surprises.
4. **Destructive operations need explicit confirmation.** `down -v`, volume
   removal, and image pruning delete data. Never run them unasked.
5. **Pin what matters.** Pin image tags (not bare `latest`) for anything you
   depend on; record intentional floating tags in a comment.

## Checklist

### 1. Inspect current state

```sh
docker compose ps -a                 # services, state, ports
docker compose config                # fully merged/rendered configuration
docker compose images                # images actually in use
docker ps --format 'table {{.Names}}\t{{.Image}}\t{{.Ports}}'  # strays not in compose
```

Note any container/volume/network that exists but is not in the compose file.
That gap *is* the drift — resolve it deliberately, don't ignore it.

### 2. Check inputs

- `.env` exists locally (never commit it; keep `.env.example` committed with
  every variable the compose file references, values blank or placeholder).
- Every `${VAR}` in the compose file is defined or has a sane `:-default`.
- No secrets hardcoded in the compose file; pass them via `.env` or
  `secrets:` / `env_file:`.
- Ports, volume names, and service names don't collide with other stacks on
  the same host (`docker compose ps` in sibling projects, `ss -tlnp`).

### 3. Validate

```sh
docker compose config -q             # quiet validation, exit code only
docker compose config                # eyeball the rendered result
```

Fix warnings (obsolete `version:`, unset variables, duplicate keys) now,
not after a failed `up`.

### 4. Apply the smallest change that works

```sh
docker compose pull                  # only if images are meant to float
docker compose build                 # only services with build:
docker compose up -d                 # create/recreate what changed
docker compose up -d --remove-orphans  # only after confirming orphans are dead weight
```

Prefer `up -d <service>` for a single-service change over recreating the
whole stack. Remember: editing `compose.yml` does **not** restart running
containers — a recreate (`up -d`) is required, and bind-mounted source edits
are the exception, not the rule.

### 5. Verify

```sh
docker compose ps                    # all services up, ports as expected
docker compose logs --tail=100 <service>
docker compose exec <service> <healthcheck-or-probe>   # e.g. curl, wget, pg_isready
curl -fsS http://localhost:<published-port>/           # from the host, as a user would
```

Check healthchecks (`docker compose ps` shows `(healthy)`), restart loops
(`docker compose ps` + logs), and that the published port actually answers.

### 6. Stop / clean up

```sh
docker compose down                  # stop + remove containers/networks, keep volumes
docker compose down -v               # ALSO deletes volumes — data loss, confirm first
```

State explicitly which form you ran and whether volumes survived.

## Common failure modes

| Symptom | Likely cause | Fix |
|---|---|---|
| Config edit has no effect | Running container predates the edit | `docker compose up -d <service>` to recreate |
| Port already allocated | Stray container or another stack owns the port | `docker ps` / `ss -tlnp`; remove the stray deliberately |
| Service serves old code | Image not rebuilt, or code baked into image not bind-mounted | `docker compose build <service>` then `up -d` |
| Orphan warnings | Service removed/renamed in file, container left behind | Confirm it's dead weight, then `--remove-orphans` |
| Works after `down -v`, breaks after | State lived only in a volume / `.env` mismatch | Fix the file or `.env`; don't paper over with volume deletion |
| Variable empty in container | `.env` not where Compose was invoked from, or unset var | Run from the compose file's directory; check `docker compose config` |

## Done when

- `docker compose config` renders cleanly and matches intent
- `docker compose ps` shows every service up/healthy with expected ports
- The service answers on its published port (verified, not assumed)
- No unexplained stray containers remain, and any destructive step taken
  (volumes removed, orphans pruned) was confirmed and reported
- `.env.example` is updated if new variables were introduced
