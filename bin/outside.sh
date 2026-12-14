#!/usr/bin/env bash
#
# SASM Foundations - Assignment 2 - test your server from the outside
#
# Runs one command in a throwaway container that is NOT your server. From
# there, your host machine is reachable as "host.docker.internal", so the
# command goes through the same published ports a client would use.
# Useful when your host has no dig (Windows, macOS without Homebrew).
#
#   ./bin/outside.sh dig @host.docker.internal -p <your DNS port> www.<your domain>
#   ./bin/outside.sh                  (an interactive shell; type exit to leave)
#
set -euo pipefail
export MSYS_NO_PATHCONV=1
IMAGE=sasm-pe2-server
if ! docker image inspect "$IMAGE" >/dev/null 2>&1; then
  echo "Image $IMAGE not found. Start your server first: docker compose up -d --build" >&2
  exit 1
fi
if [ $# -eq 0 ]; then
  exec docker run --rm -it --add-host host.docker.internal:host-gateway "$IMAGE" bash
fi
exec docker run --rm --add-host host.docker.internal:host-gateway "$IMAGE" "$@"
