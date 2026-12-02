#!/usr/bin/env bash
# Mount <host>:/ via sshfs and open <remote-path> in yazi.
# Used by the kitty watcher yazi_in_kitty.py, but works standalone as well.
#
# Usage: sshfs-open.sh [-p port] [-i identity_file] <host> [remote-path]
#
# An existing sshfs.yazi mount of <host>:/ in ~/mnt/<host> is reused and kept.
# Otherwise a private mount is created and unmounted again when yazi exits.
#
# If YAZI_IN_KITTY_WINDOW is set, yazi's dir changes are sent as input to that
# kitty window (the ssh shell waiting in `y`, see .bashrc) via kitty's local
# remote control socket.
set -o pipefail

port=""
identity=""
while getopts "p:i:" opt; do
  case "$opt" in
  p) port="$OPTARG" ;;
  i) identity="$OPTARG" ;;
  *) exit 2 ;;
  esac
done
shift $((OPTIND - 1))

host="$1"
remote_path="${2:-/}"
if [[ -z "$host" ]]; then
  echo "Usage: $0 [-p port] [-i identity_file] <host> [remote-path]" >&2
  exit 2
fi

# Prints the mount source (e.g. "host:/") of a mountpoint, empty if not mounted
mount_source() {
  mount | awk -v mp="$1" '$2 == "on" && $3 == mp { print $1; exit }'
}

unmount() {
  if command -v fusermount3 >/dev/null; then
    fusermount3 -u "$1" 2>/dev/null || fusermount3 -uz "$1"
  elif command -v fusermount >/dev/null; then
    fusermount -u "$1" 2>/dev/null || fusermount -uz "$1"
  else
    umount "$1" 2>/dev/null || diskutil unmount force "$1" >/dev/null
  fi
}

# Send a status line to the waiting ssh shell
send() {
  [[ -n "$YAZI_IN_KITTY_WINDOW" ]] || return 0
  printf '%s\n' "$1" | kitten @ send-text --match "id:$YAZI_IN_KITTY_WINDOW" --stdin >/dev/null 2>&1
}

# Send a local path below the mount as remote path, ignore paths outside of it
send_dir() {
  local path="$2"
  [[ "$path" == "$mount_point" || "$path" == "$mount_point"/* ]] || return 0
  path="${path#"$mount_point"}"
  send "$1 $(printf %s "${path:-/}" | base64 | tr -d '\n')"
}

owned_mount=""
sub_pid=""
fifo=""
cwd_file="$(mktemp -t "yazi-cwd.XXXXXX")"

cleanup() {
  trap - EXIT HUP TERM INT
  [[ -n "$sub_pid" ]] && kill "$sub_pid" 2>/dev/null
  [[ -n "$fifo" ]] && rm -f "$fifo"
  [[ -s "$cwd_file" ]] && send_dir c "$(cat "$cwd_file")"
  send x
  rm -f "$cwd_file"
  if [[ -n "$owned_mount" ]]; then
    unmount "$owned_mount" && rmdir "$owned_mount" 2>/dev/null
  fi
}
trap cleanup EXIT
trap 'exit 129' HUP TERM INT

fail() {
  echo "$1" >&2
  read -rp "Press enter to close."
  exit 1
}

mount_point="$HOME/mnt/$host"
if [[ "$(mount_source "$mount_point")" != *:/ ]] || ! ls "$mount_point" >/dev/null 2>&1; then
  mount_point="${XDG_RUNTIME_DIR:-${TMPDIR:-/tmp}}/yazi-in-kitty/$host-$$"
  mkdir -p "$mount_point"
  opts="reconnect,ConnectTimeout=5,compression=yes,ServerAliveInterval=15,ServerAliveCountMax=3"
  [[ -n "$identity" ]] && opts+=",IdentityFile=$identity"
  [[ -n "$port" ]] && opts+=",port=$port"

  echo "Mounting $host:/ ..."
  if ! sshfs "$host:/" "$mount_point" -o "$opts"; then
    rmdir "$mount_point" 2>/dev/null
    fail "Failed to mount $host:/"
  fi
  owned_mount="$mount_point"
fi

# Follow yazi's dir changes via its DDS instead of --local-events, which would
# take over yazi's stdout and break programs it opens (e.g. neovim). Events
# look like `cd,<receiver>,<sender>,{"tab":1,"url":"/path"}`.
client_id="$$"
fifo="$(mktemp -u -t "yazi-events.XXXXXX")"
mkfifo "$fifo"
# `ya sub` exits if no yazi instance is running (yet), so keep reconnecting
(
  trap 'kill "$ya_pid" 2>/dev/null; exit' TERM
  while :; do
    ya sub cd 2>/dev/null &
    ya_pid=$!
    wait "$ya_pid"
    sleep 0.2
  done
) >"$fifo" &
sub_pid=$!
while IFS=, read -r kind _ sender json; do
  [[ "$kind" == cd && "$sender" == "$client_id" ]] && send_dir p "$(jq -r .url <<<"$json")"
done <"$fifo" &
loop_pid=$!

yazi --client-id="$client_id" --cwd-file="$cwd_file" "$mount_point$remote_path"

# Let the loop finish its last sends before cleanup sends the final cd
kill "$sub_pid" 2>/dev/null
wait "$loop_pid"
rm -f "$fifo"
