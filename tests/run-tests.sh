#!/usr/bin/env bash
set -euo pipefail

root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=../lib/docker_cleanup.sh
source "$root/lib/docker_cleanup.sh"

tmp_dir="$(mktemp -d)"
trap 'rm -rf "$tmp_dir"' EXIT
passed=0
failed=0

check() {
  local name="$1"
  local expected="$2"
  local actual="$3"
  if [ "$expected" = "$actual" ]; then
    passed=$((passed + 1))
  else
    printf 'FAIL %s: expected [%s] got [%s]\n' "$name" "$expected" "$actual" >&2
    failed=$((failed + 1))
  fi
}

test_trim() {
  check "trim spaces" "alpha" "$(trim '  alpha  ')"
}

test_is_true() {
  if is_true "TRUE"; then passed=$((passed + 1)); else failed=$((failed + 1)); fi
  if is_true "no"; then failed=$((failed + 1)); else passed=$((passed + 1)); fi
}

test_parse_config() {
  cat > "$tmp_dir/cleanup.toml" <<'TOML'
[cleanup]
confirm = false
container_filter = "status=created"
image_filter = "dangling=true"

[docker]
command = "podman"
TOML
  parse_config "$tmp_dir/cleanup.toml"
  check "confirm" "false" "$CONFIG_CONFIRM"
  check "container filter" "status=created" "$CONFIG_CONTAINER_FILTER"
  check "image filter" "dangling=true" "$CONFIG_IMAGE_FILTER"
  check "docker command" "podman" "$CONFIG_DOCKER_CMD"
}

test_default_config() {
  cat > "$tmp_dir/defaults.toml" <<'TOML'
[cleanup]
confirm = true
TOML
  parse_config "$tmp_dir/defaults.toml"
  check "default container filter" "status=exited" "$CONFIG_CONTAINER_FILTER"
  check "default image filter" "dangling=true" "$CONFIG_IMAGE_FILTER"
  check "default docker command" "docker" "$CONFIG_DOCKER_CMD"
}

test_remove_ids_dry_run() {
  CONFIG_DOCKER_CMD="docker"
  local output
  output="$(remove_ids container 1 abc123 def456)"
  check "dry run first" "[dry-run] docker container rm abc123" "$(printf '%s\n' "$output" | sed -n '1p')"
  check "dry run second" "[dry-run] docker container rm def456" "$(printf '%s\n' "$output" | sed -n '2p')"
}

test_trim
test_is_true
test_parse_config
test_default_config
test_remove_ids_dry_run

printf 'passed: %s\n' "$passed"
if [ "$failed" -ne 0 ]; then
  printf 'failed: %s\n' "$failed" >&2
  exit 1
fi
