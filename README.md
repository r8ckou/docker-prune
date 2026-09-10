# docker-prune

Tiny bash wrapper for clearing stopped containers and dangling images. It reads a TOML policy, shows what it found, and asks once before removing anything.

## What it does
- Reads `config/cleanup.toml`; missing file stops the run.
- Lists stopped containers with `status=exited`.
- Lists dangling images with `dangling=true`.
- Prints a count summary before touching Docker.
- Prompts unless `--yes` is passed.
- Supports `--dry-run` to print removal commands only.
- Never removes running containers or tagged images.

## Usage
```sh
bin/docker-prune --dry-run
bin/docker-prune
bin/docker-prune --yes --config config/cleanup.toml
```

Example:
```text
containers: 2
images: 1
remove stopped containers and dangling images? [y/N]
```

## Config
```toml
[cleanup]
confirm = true
container_filter = "status=exited"
image_filter = "dangling=true"

[docker]
command = "docker"
```
Set `command = "podman"` if that is your runtime. Keep `confirm = true` for interactive hosts.

## Caveats
- Filters are passed directly to Docker; quote unusual values in TOML.
- A single failed `rm` stops the run because the script uses `set -e`.
- No scheduling is included; pair it with your own cron entry.
- Tested with bash 4 and later.

## Tests
```sh
tests/run-tests.sh
```
