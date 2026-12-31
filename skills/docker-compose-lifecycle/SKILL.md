---
name: docker-compose-lifecycle
description: Manage Docker Compose v2 stacks through their full lifecycle (inspect, validate, build, up, recreate, logs, down) without configuration drift. Use whenever starting, stopping, rebuilding, or changing a compose-based stack, editing compose.yml/.env or env_file:, adding a service, port, or volume, or when running containers disagree with the compose file.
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
- A container can't reach a sibling service via `localhost`
- A dependency starts but isn't ready: healthcheck / startup-order trouble
- Deciding between `restart`, `up -d`, and `--force-recreate` after a change

## Principles

1. **The compose file + `.env` are the only source of truth.** Never `docker
   run` a sidecar next to Compose, never edit a running container, never rely
   on state that exists only in a container or in your shell history.
2. **Inspect before you change.** Know what is actually running before acting.
3. **Validate before you apply.** `docker compose config` renders the merged
   result — read it; it catches interpolation and merge surprises.
4. **Recreate, don't restart.** `docker compose restart` relaunches the
   existing containers with their old config; only `up -d` applies file
   changes. Bind-mounted source is the one exception.
5. **Destructive operations need explicit confirmation.** `down -v`, volume
   removal, and image pruning delete data. Never run them unasked. Mark
   volumes that must survive as `external: true`.
6. **Pin what matters.** Pin image tags (not bare `latest`) for anything you
   depend on; record intentional floating tags in a comment.

## Checklist

### 1. Inspect current state

```sh
docker compose ps -a                 # services, state, ports
docker compose ls                    # every compose project on this host
docker compose images                # images actually in use
docker ps --format 'table {{.Names}}\t{{.Image}}\t{{.Ports}}'  # strays
```

Note any container/volume/network that exists but is not in the compose file.
That gap *is* the drift — resolve it deliberately, don't ignore it.

### 2. Check inputs

```sh
grep -n '\${' compose.yml            # every interpolation site to satisfy
git check-ignore .env                # exit 0 = .env stays out of git
```

- `.env` exists locally (never commit it; keep `.env.example` committed with
  every variable the compose file references, values blank or placeholder).
- Every `${VAR}` above is defined or has a `:-default`; use `${VAR:?msg}`
  for must-haves so they fail at `config` time, not at runtime.
- No secrets hardcoded in the compose file — pass them via `.env` or
  `secrets:` / `env_file:`. `.env` only fills `${VAR}` at render time;
  `environment:` / `env_file:` are what inject variables into containers.
- Ports, volume names, and service names don't collide with other stacks on
  the same host (`docker compose ls`, `ss -tlnp`).

### 3. Validate

```sh
docker compose config -q             # quiet validation, exit code only
docker compose config                # eyeball the rendered result
```

Fix warnings (obsolete `version:`, unset variables, duplicate keys) now,
not after a failed `up`.

### 4. Build or pull what changed

```sh
docker compose pull                  # only if image tags are meant to float
docker compose build                 # only services with build:
docker compose up -d --build <svc>   # rebuild + recreate in one step
docker compose build --no-cache <svc>  # last resort: the cache is lying
```

`build` alone does not recreate containers — `up -d` still applies it.

### 5. Apply the smallest change that works

```sh
docker compose up -d                 # create/recreate what changed
docker compose up -d --no-deps <svc>  # one service, dependencies untouched
docker compose up -d --force-recreate <svc>  # recreate despite no diff
docker compose up -d --remove-orphans  # only after confirming orphans
```

Prefer `up -d <svc>` for a single-service change over recreating the stack.

### 6. Verify

```sh
docker compose up -d --wait          # block until running/healthy
docker compose ps                    # all services up, ports as expected
docker compose logs --tail=100 <svc>
docker compose exec <svc> <probe>    # e.g. curl, wget, pg_isready
curl -fsS http://localhost:<published-port>/   # from the host, as a user
```

`--wait` exits non-zero if health never passes. `docker compose ps` shows
`(healthy)`; chase restart loops with `logs` before declaring victory.

### 7. Stop / clean up

```sh
docker compose down                  # remove containers/networks, keep volumes
docker compose down -v               # ALSO deletes volumes — confirm first
```

`down -v` also removes anonymous volumes; `external: true` volumes survive
it. State explicitly which form you ran and whether volumes survived.

## Common failure modes

| Symptom | Likely cause | Fix |
|---|---|---|
| Config edit has no effect | Container predates the edit; `restart` won't apply it | `docker compose up -d <svc>` to recreate |
| Port already allocated | Stray container or another stack owns the port | `docker ps`, `ss -tlnp`; remove the stray deliberately |
| Service serves old code | Image not rebuilt, or code baked in, not bind-mounted | `docker compose up -d --build <svc>` |
| Orphan warnings | Service removed/renamed, container left behind | Confirm dead weight, then `--remove-orphans` |
| Works after `down -v`, breaks after | State lived only in a volume / `.env` mismatch | Fix the file or `.env`; don't paper over with deletion |
| Variable empty or wrong in container | Unset at interpolation, never injected, or shadowed by an exported shell var | Compare `docker compose config`; add `environment:` / `env_file:` |
| App can't reach sibling via `localhost` | `localhost` inside a container is that container | Call siblings by service name: `http://db:5432` |
| Dependency not ready at boot | `depends_on` short form orders start, not readiness | Healthcheck on the dep + `condition: service_healthy` |
| Same stack running twice; ghost owns the port | Different project name — another directory or `-p` | `docker compose ls`; `docker compose -p <name> down` the stale one |
| Updated image never arrives | `up -d` reuses the local tag; it never pulls | `docker compose pull <svc>` then `up -d`, or `pull_policy: always` |

## Done when

- `docker compose config` renders cleanly and matches intent
- `docker compose ps` shows every service up/healthy on expected ports
- The published port answers from the host (`curl -fsS localhost:<port>/`)
- Siblings reach each other by service name, not `localhost`
- `docker ps` shows no containers this project can't account for
- Any destructive step (`down -v`, `--remove-orphans`) was confirmed and reported
- `.env.example` updated if variables were added, removed, or renamed
