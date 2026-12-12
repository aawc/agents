---
name: cloudflare-tunnel-dns
description: Manage Cloudflare Tunnel (cloudflared) ingress rules and DNS routing for exposed hostnames. Use whenever adding, changing, or debugging a tunnel hostname, ingress rule, CNAME route, or 502/1033/404 errors through a tunnel, or when deciding between locally-managed and remotely-managed (dashboard) tunnel configuration.
---

# Cloudflare Tunnel & DNS

Cloudflare Tunnels fail in boring, diagnosable ways — but only if you first
establish *which* configuration is authoritative. Most tunnel incidents are
two configs (local file vs. dashboard) fighting, or DNS pointing at the
wrong tunnel.

## When to use

- Adding/removing/changing a hostname served through a tunnel
- Debugging tunnel errors: 502 Bad Gateway, 1033, 404 from Cloudflare,
  "tunnel not found", connection refused at the origin
- Touching `cloudflared` config, tunnel credentials, or DNS records that
  point at `*.cfargotunnel.com`
- Deciding local (file-managed) vs. remote (dashboard-managed) config

## Safety rules

1. **Never print or commit tunnel tokens or credentials.** `cloudflared
   tunnel token <name>`, the credentials JSON (`<tunnel-id>.json`), and
   `TUNNEL_TOKEN` env values are secrets. Reference them by name/path only.
2. **Never delete a DNS record or tunnel without confirming the exact
   hostname and tunnel ID with the user.** A CNAME may be the only route to
   a production service.
3. **Establish the management mode first** (see step 1). Editing the wrong
   config is the #1 self-inflicted tunnel outage.

## Checklist

### 1. Identify the tunnel and its management mode

```sh
cloudflared tunnel list                       # name, ID, connections, created
cloudflared tunnel info <name-or-id>          # connectors + recent status
cloudflared tunnel route dns <name> <host>    # dry check: what DNS would be created
```

- **Locally managed:** config lives in `~/.cloudflared/config.yml` (or
  `/etc/cloudflared/config.yml`); credentials JSON sits next to it. The
  local file is authoritative.
- **Remotely managed:** config lives in the Cloudflare dashboard / API
  ("Public Hostname" routes). A local `config.yml` is ignored or misleading.
  Edit it in the dashboard/API, not on disk.

If both exist, stop and reconcile before changing anything — say which one
wins and why.

### 2. Review ingress rules (order matters)

```sh
cloudflared tunnel ingress validate           # local config only
cloudflared tunnel ingress rule <url>         # which rule matches a URL
```

Rules are evaluated top-down, **first match wins**. A catch-all
(`hostname: "*"` or no hostname) placed too early shadows everything below
it. Every config must end with a catch-all `404` rule:

```yaml
ingress:
  - hostname: app.example.com
    service: http://localhost:8080
  - hostname: "*.example.com"
    service: http://localhost:3000
  - service: http_status:404        # required catch-all, keep it last
```

Check the origin service is actually listening on that host:port
(`ss -tlnp`, `curl -v http://localhost:<port>/`) before blaming the tunnel.

### 3. Route DNS

```sh
cloudflared tunnel route dns <tunnel-name> <hostname>
# creates: <hostname>  CNAME  <tunnel-id>.cfargotunnel.com  (proxied)
```

- One hostname → one tunnel CNAME. Wildcards need a wildcard CNAME
  (`*.example.com`) and a matching ingress hostname rule.
- Proxied (orange cloud) is required for tunnel hostnames; DNS-only records
  pointing at `cfargotunnel.com` will not traverse the tunnel.
- If the record already exists pointing at a *different* tunnel ID, that's
  the bug — confirm intent before overwriting.

### 4. Verify end to end

```sh
dig +short <hostname>                 # CNAME chain ends at the right tunnel ID
curl -sI https://<hostname>/          # status + server header, from outside the origin
cloudflared tunnel info <name>        # connector count > 0, no recent errors
journalctl -u cloudflared --since '-5 min'   # or the service manager in use
```

Work outside-in: DNS resolves → Cloudflare edge answers → tunnel connector
connected → origin responds. Fix the first broken layer only.

### 5. Apply changes

- Local mode: edit `config.yml`, `cloudflared tunnel ingress validate`,
  then restart/reload the `cloudflared` service.
- Remote mode: change the Public Hostname route in the dashboard/API; no
  local restart needed, but re-check `tunnel info` for connector errors.
- After any change, re-run step 4. "Config saved" is not verification.

## Common failure modes

| Symptom | Likely cause | Fix |
|---|---|---|
| 502 Bad Gateway | Tunnel up, origin down/wrong port | Check origin listens; fix ingress `service:` |
| 1033 | Tunnel has no active connectors | `tunnel info`; restart `cloudflared` service |
| 404 from Cloudflare | No ingress rule matched | Add rule above the catch-all; check hostname spelling |
| Works on LAN, not via hostname | DNS CNAME missing/wrong tunnel | `tunnel route dns`; verify with `dig` |
| Local edit has no effect | Tunnel is remotely managed | Edit dashboard config instead |
| Dashboard edit has no effect | Local config overriding / stale connector | Reconcile mode (step 1); restart connector |
| TLS/redirect loop | Origin forcing HTTPS or redirect to itself | Point ingress at the origin's plain-HTTP port or fix origin |

## Done when

- Management mode (local vs. remote) was identified and stated
- `dig` shows the hostname CNAME'd to the intended tunnel ID
- `curl -sI https://<hostname>/` returns the origin's real response
- `cloudflared tunnel info` shows ≥1 healthy connector, no new errors
- No token/credentials were printed, logged, or committed
