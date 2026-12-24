set shell := ["bash", "-euo", "pipefail", "-c"]

repo := env_var_or_default("GHA_REPO", "vic/vic")
workflow := env_var_or_default("GHA_WORKFLOW", "macos-worker.yml")
runner := env_var_or_default("GHA_RUNNER", "macos-15")
duration := env_var_or_default("GHA_DURATION", "120")
ccgem_port := env_var_or_default("CCGEM_PORT", "8788")

# List available tasks
default:
    @just --list

# Trigger a fresh macOS Nix SSH worker on GitHub Actions
start:
    gh workflow run "{{workflow}}" -R "{{repo}}" \
      -f runner="{{runner}}" \
      -f duration_minutes="{{duration}}" \
      -f ccgem_port="{{ccgem_port}}"
    @sleep 2
    @just status

# Show latest macOS worker runs
status:
    gh run list -R "{{repo}}" --workflow="{{workflow}}" --limit 5

# Print the SSH connect line (with ccgem reverse port-forward) from the latest run
logs run_id="":
    #!/usr/bin/env bash
    set -euo pipefail
    rid="{{run_id}}"
    if [ -z "$rid" ]; then
      rid=$(gh run list -R "{{repo}}" --workflow="{{workflow}}" --limit 1 --json databaseId --jq '.[0].databaseId')
    fi
    gh run view "$rid" -R "{{repo}}" --log | grep -E "WORKER READY|ssh -o StrictHostKeyChecking|touch /tmp/stop-worker" | tail -n 10

# Cancel the latest running macOS worker
stop run_id="":
    #!/usr/bin/env bash
    set -euo pipefail
    rid="{{run_id}}"
    if [ -z "$rid" ]; then
      rid=$(gh run list -R "{{repo}}" --workflow="{{workflow}}" --status in_progress --limit 1 --json databaseId --jq '.[0].databaseId')
    fi
    [ -n "$rid" ] && [ "$rid" != "null" ] || { echo "No active run found."; exit 0; }
    gh run cancel "$rid" -R "{{repo}}"

# Validate Nix flake syntax and workflow YAML
check:
    nix flake check --no-build
    @echo "GHA_CHECK=PASS"
