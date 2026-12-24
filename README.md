# macOS Nix SSH Worker (GitHub Actions)

Manual GitHub Actions workflow (`macos-worker.yml` on `main`, checking out the `gha` branch) that boots a macOS runner with Nix, builds a minimal key-only `sshd` authorized strictly by `https://github.com/vic.keys`, and connects privately via **Tailscale** (`secrets.TS_AUTHKEY`, recommended) or falls back to `bore.pub` if `TS_AUTHKEY` is unset.

## One-time Tailscale Setup

Add an ephemeral, reusable Tailscale auth key as repository secret `TS_AUTHKEY` on `vic/vic`:
```bash
gh secret set TS_AUTHKEY -R vic/vic
```

## Short Commands (`just`)

```bash
just start    # trigger macOS worker (default: macos-15, 120m, port 8788)
just status   # list recent runs
just logs     # print the exact `ssh -p ... -R 8788:127.0.0.1:8788 ...` command
just stop     # cancel active run early (or `touch /tmp/stop-worker` inside SSH)
just check    # validate flake
```

Override defaults with env vars when needed: `GHA_RUNNER=macos-14 GHA_DURATION=180 CCGEM_PORT=8788 just start`.

## Typical `stigi-darwin` Session

1. Locally, start `ccgem` dual API on `:8788`:
   ```bash
   cd ~/hk/ccgem && nix develop -c just api . 8788
   ```
2. Trigger and connect to the macOS worker:
   ```bash
   cd ~/hk/vic/gha && just start && just logs
   # run the printed ssh command (includes -R 8788:127.0.0.1:8788)
   ```
3. Inside the macOS runner:
   - `git clone` / `jj git clone` your `stigi-darwin` remote, work with `pi` pointed at `http://127.0.0.1:8788`, verify LLVM Darwin bootstrap.
   - `jj git push` your changes back before the runner timeout (or `touch /tmp/stop-worker` when done).

## Security

- `PasswordAuthentication no`, `KbdInteractiveAuthentication no`, `PubkeyAuthentication yes`, `PermitRootLogin no`, `AllowUsers runner`.
- Authorized keys are fetched live from `https://github.com/<gh_user>.keys` (fails closed if empty).
- `AllowTcpForwarding yes` with `GatewayPorts no` (so forwarded `8788` binds loopback only).
- GitHub Actions executes workflows from the repository root `.github/workflows/macos-worker.yml` on the default branch (`main`).
