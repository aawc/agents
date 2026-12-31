---
name: cloudflare-tunnel-dns
description: Manage Cloudflare Tunnel (cloudflared) ingress rules and DNS routing for exposed hostnames. Use whenever adding, changing, or debugging a tunnel hostname, ingress rule, or CNAME route; debugging 502/1033/404 errors through a tunnel; checking connector health or restarting the cloudflared service; or deciding between locally-managed (config.yml) and remotely-managed (dashboard) tunnels.
---

# Cloudflare Tunnel & DNS

Most incidents: two configs (local file vs. dashboard) fighting, DNS
aimed at the wrong tunnel, or an origin that was never listening.

## When to use

- Adding/removing/changing a hostname served through a tunnel
- Debugging `502`, `1033`, `404`, "tunnel not found", or refused-at-origin
- Touching `cloudflared` config, credentials, or DNS at `*.cfargotunnel.com`
- Deciding local (file-managed) vs. remote (dashboard-managed) config
- Installing, restarting, or health-checking the `cloudflared` connector
- Deleting a tunnel or decommissioning a hostname (dangling CNAMEs)

## Safety rules

1. **Never print or commit tunnel tokens or credentials.** `cloudflared
   tunnel token <name>`, the credentials JSON (`<tunnel-id>.json`), and
   `TUNNEL_TOKEN` values are secrets. A token-installed service embeds
   the token in its systemd `ExecStart` — never paste unit files.
2. **Never delete a DNS record or tunnel without confirming the exact
   hostname and tunnel ID with the user.**
3. **Establish the management mode first** (step 1). Editing the wrong
   config is the #1 self-inflicted tunnel outage.
4. **`cloudflared tunnel route dns` writes DNS** — it creates or updates
   a real CNAME. It is not a dry run.

## Checklist

### 1. Identify the tunnel and its management mode

```sh
cloudflared tunnel list               # tunnel IDs + connector counts
cloudflared tunnel info <name-or-id>  # connectors + recent status
```

- **Locally managed:** ingress lives in `~/.cloudflared/config.yml` or
  `/etc/cloudflared/config.yml`; the local file is authoritative.
- **Remotely managed:** connector runs with a token; ingress lives in
  dashboard "Public Hostname" routes; local `config.yml` is ignored.

If both exist, stop and reconcile — say which config wins and why.

### 2. Find the config the running service actually uses

```sh
systemctl cat cloudflared             # ExecStart shows --config / --token
ps aux | grep '[c]loudflared'         # flags of the live process
```

Editing a `config.yml` the service never reads is a classic no-effect edit.

### 3. Review ingress rules (order matters)

```sh
cloudflared tunnel ingress validate   # local config only
cloudflared tunnel ingress rule https://app.example.com/
```

Rules are evaluated top-down, **first match wins**; a `hostname: "*"`
placed too early shadows everything below it. The last rule must be a
catch-all `404`. A complete local config:

```yaml
tunnel: <tunnel-id>
credentials-file: /etc/cloudflared/<tunnel-id>.json
ingress:
  - hostname: app.example.com
    service: http://localhost:8080
  - hostname: "*.example.com"
    service: http://localhost:3000
  - service: http_status:404        # required catch-all, keep it last
```

### 4. Check the origin before blaming the tunnel

```sh
ss -tlnp | grep ':8080'              # is anything listening on that port?
curl -sv http://localhost:8080/     # does the origin answer at all?
```

Self-signed HTTPS origin → TLS error in `cloudflared` logs, `502` at
the edge — use the plain-HTTP port or `originRequest.noTLSVerify: true`.

### 5. Route DNS

```sh
cloudflared tunnel route dns <tunnel-name> <hostname>
# creates: <hostname>  CNAME  <tunnel-id>.cfargotunnel.com  (proxied)
```

- One hostname → one tunnel CNAME. Wildcards need a wildcard CNAME
  (`*.example.com`) and a matching ingress hostname rule.
- Proxied (orange cloud) is required; DNS-only records pointing at
  `cfargotunnel.com` will not traverse the tunnel.
- A conflicting record with the same name (A/AAAA, or a CNAME to a
  *different* tunnel) must be removed or repointed deliberately.

### 6. Verify end to end

```sh
dig +short <hostname>                 # CNAME ends at the right tunnel ID
curl -sI https://<hostname>/          # status + headers, from outside
cloudflared tunnel info <name>        # connector count > 0, no errors
journalctl -u cloudflared --since '-5 min'  # or the service manager in use
```

Work outside-in: DNS resolves → edge answers → connector connected →
origin responds. Fix the first broken layer only.

### 7. Apply changes

```sh
cloudflared tunnel ingress validate  # local mode: must pass first
sudo systemctl restart cloudflared   # local mode: pick up new config
```

- Remote mode: edit the Public Hostname in the dashboard; recheck `tunnel info`.
- Deleting a tunnel: stop connectors, run `cloudflared tunnel delete
  <name>`, then remove the now-dangling CNAME.
- After any change, re-run step 6. "Config saved" is not verification.

## Common failure modes

| Symptom | Likely cause | Fix |
|---|---|---|
| `502` Bad Gateway | Tunnel up, origin down/wrong port | Check origin listens (step 4); fix `service:` |
| `502`, connector logs a TLS error | Origin HTTPS w/ self-signed cert | Plain-HTTP port or `originRequest.noTLSVerify: true` |
| `1033` | Tunnel has no active connectors | `tunnel info`; restart service; check `journalctl` |
| `1033` after a tunnel was deleted | CNAME still points at `<old-id>.cfargotunnel.com` | Delete or repoint the DNS record |
| `404` from Cloudflare | No ingress rule matched | Add rule above the catch-all; check spelling |
| Works on LAN, not via hostname | DNS CNAME missing/wrong tunnel | `tunnel route dns`; verify with `dig` |
| Local or dashboard edit has no effect | Tunnel managed from the other side | Reconcile mode (step 1); edit the authoritative config |
| Connector flaps; logs mention QUIC/UDP | Network blocks UDP 7844 | `protocol: http2` in config or `--protocol http2` |
| Redirect loop | Origin forces HTTPS or redirects to itself | Point ingress at plain-HTTP port or fix origin |

## Done when

- Management mode identified and stated (`config.yml` path or dashboard)
- `cloudflared tunnel ingress validate` passes; catch-all `404` is last
- `dig` shows the hostname CNAME'd to the intended tunnel ID
- `curl -sI https://<hostname>/` returns the origin's real response
- `cloudflared tunnel info` shows ≥1 healthy connector, no new errors
- No secrets printed or committed (`TUNNEL_TOKEN`, `<tunnel-id>.json`)
