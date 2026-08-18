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

require_command() {
  command -v "$1" >/dev/null 2>&1 || die "missing command: $1"
}

list_containers() {
  "$CONFIG_DOCKER_CMD" ps -aq --filter "$CONFIG_CONTAINER_FILTER"
}

list_images() {
  "$CONFIG_DOCKER_CMD" images -q --filter "$CONFIG_IMAGE_FILTER"
}

remove_ids() {
  local resource="$1"
  local dry_run="$2"
  shift 2
  local id
  for id in "$@"; do
    [ -z "$id" ] && continue
    if [ "$dry_run" -eq 1 ]; then
      printf '[dry-run] %s %s rm %s\n' "$CONFIG_DOCKER_CMD" "$resource" "$id"
    else
      "$CONFIG_DOCKER_CMD" "$resource" rm "$id" >/dev/null
    fi
  done
}

cleanup_main() {
  local assume_yes="$1"
  local dry_run="$2"
  local container_output image_output reply
  local -a container_ids=()
  local -a image_ids=()

  require_command "$CONFIG_DOCKER_CMD"
  container_output="$(list_containers)" || die "docker ps failed"
  image_output="$(list_images)" || die "docker images failed"

  if [ -n "$container_output" ]; then
    mapfile -t container_ids <<< "$container_output"
  fi
  if [ -n "$image_output" ]; then
    mapfile -t image_ids <<< "$image_output"
  fi

  printf 'containers: %s\n' "${#container_ids[@]}"
  printf 'images: %s\n' "${#image_ids[@]}"

  if [ "${#container_ids[@]}" -eq 0 ] && [ "${#image_ids[@]}" -eq 0 ]; then
    printf 'nothing to clean\n'
    return 0
  fi

  if [ "$assume_yes" -ne 1 ] && is_true "$CONFIG_CONFIRM"; then
    printf 'remove stopped containers and dangling images? [y/N] '
    read -r reply || reply=""
    case "${reply,,}" in
      y|yes) ;;
      *) printf 'aborted\n'; return 1 ;;
    esac
  fi

  if [ "${#container_ids[@]}" -gt 0 ]; then
    remove_ids container "$dry_run" "${container_ids[@]}"
  fi
  if [ "${#image_ids[@]}" -gt 0 ]; then
    remove_ids image "$dry_run" "${image_ids[@]}"
  fi
  printf 'done\n'
}
