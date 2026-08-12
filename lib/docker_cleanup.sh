#!/usr/bin/env bash
# shellcheck shell=bash

trim() {
  local value="$1"
  value="${value#"${value%%[![:space:]]*}"}"
  value="${value%"${value##*[![:space:]]}"}"
  printf '%s' "$value"
}

die() {
  printf 'docker-prune: %s\n' "$*" >&2
  exit 1
}

is_true() {
  case "${1,,}" in
    1|true|yes|on) return 0 ;;
    *) return 1 ;;
  esac
}

parse_config() {
  local file="$1"
  local line section key value
  [ -r "$file" ] || die "cannot read config: $file"
  CONFIG_CONFIRM="true"
  CONFIG_CONTAINER_FILTER="status=exited"
  CONFIG_IMAGE_FILTER="dangling=true"
  CONFIG_DOCKER_CMD="docker"
  section=""
  while IFS= read -r line || [ -n "$line" ]; do
    line="${line%%#*}"
    line="$(trim "$line")"
    [ -z "$line" ] && continue
    case "$line" in
      "["*"]")
        section="${line:1:${#line}-2}"
        continue
        ;;
    esac
    case "$line" in
      *=*) ;;
      *) die "invalid config line: $line" ;;
    esac
    key="$(trim "${line%%=*}")"
    value="$(trim "${line#*=}")"
    value="$(printf '%s' "$value" | tr -d '"')"
    case "$section.$key" in
      cleanup.confirm) CONFIG_CONFIRM="$value" ;;
      cleanup.container_filter) CONFIG_CONTAINER_FILTER="$value" ;;
      cleanup.image_filter) CONFIG_IMAGE_FILTER="$value" ;;
      docker.command) CONFIG_DOCKER_CMD="$value" ;;
      *) ;;
    esac
  done < "$file"
}
