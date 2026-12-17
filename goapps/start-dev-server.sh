#!/usr/bin/env bash
# Run iam + finance + frontend together. PROD=1 ./start-dev-server.sh = production frontend.
# Ctrl-C (or any service dying) stops all, then asks to restart. Enter = restart, n / Ctrl-C = quit.
# Starts infra first (no-op if already up). Each service Makefile loads its .env/.env.local.
set -u
set -m   # job control: each service gets its own process group, so we can stop it without killing ourselves
cd "$(dirname "$0")"

# Infra: v2 Postgres/PgBouncer + shared infra (classic per-service Postgres skipped).
# `up -d` only starts what isn't running; --wait blocks until healthy.
# minio-init (idempotent bucket setup) is a one-shot job, kept out of --wait since it exits.
infra() {
  (
    cd goapps-backend &&
    docker compose -f docker-compose.v2.yaml up -d --wait &&
    docker compose up -d --wait redis minio rabbitmq jaeger mailpit &&
    docker compose up -d minio-init
  ) || { echo "infra failed to start" >&2; exit 1; }
}

export FORCE_COLOR=1   # piped output isn't a TTY; keep child tools colored

declare -A names=()    # process-group id → service name

run() { # color name dir cmd...
  local color=$1 name=$2 dir=$3; shift 3
  local prefix=$'\e['"${color}m[$name]"$'\e[0m '
  (cd "$dir" && "$@" 2>&1 | sed -u "s/^/$prefix/") </dev/null &
  names[$!]=$name
}

start_all() {
  run 36 iam      goapps-backend/services/iam     make dev   # cyan
  run 35 finance  goapps-backend/services/finance make dev   # magenta
  # PROD=1: production build + start on :3000 (fast pages, no hot reload; restart to pick up changes).
  if [ "${PROD:-}" = 1 ]; then
    run 33 frontend goapps-frontend sh -c 'npm run build && npm run start' # yellow
  else
    run 33 frontend goapps-frontend npm run dev # yellow
  fi
}

# TERM every service group, give them 5s to exit (free their ports), then KILL leftovers.
stop_all() {
  local p i alive
  for p in "${!names[@]}"; do kill -TERM -- "-$p" 2>/dev/null; done
  for i in {1..50}; do
    alive=0
    for p in "${!names[@]}"; do kill -0 -- "-$p" 2>/dev/null && alive=1; done
    (( alive )) || break
    sleep 0.1
  done
  for p in "${!names[@]}"; do kill -KILL -- "-$p" 2>/dev/null; done
  for p in "${!names[@]}"; do wait "$p" 2>/dev/null; done   # reap each, else a stale status leaks into the next `wait -n`
  names=()
}

trap stop_all EXIT

while :; do
  infra
  start_all
  trap ':' INT          # Ctrl-C only interrupts the wait below
  unset dead
  wait -n -p dead       # one service died, or Ctrl-C
  [ -n "${dead:-}" ] && echo $'\n'"[${names[$dead]:-pid $dead}] exited, stopping the rest…" >&2
  stop_all
  trap - INT            # Ctrl-C at the prompt quits
  read -r -p $'\n'"Restart all services? [Y/n] " ans || { echo; exit 0; }
  [[ $ans == [nN]* ]] && exit 0
done
