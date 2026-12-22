# shellcheck shell=bash
# Loads .local_env/activate.sh of the current dir, if it is trusted. Sourced by .bashrc
# and .zshrc from ~/.env_scripts.
#
# .local_env/activate.sh is only sourced if the content of the whole dir was approved
# with trust_local_env. The approved state is stored outside of the project, so it
# can't be tampered with from within a dev container.
#
# Set LOCAL_ENV_AUTO_TRUST=1 to trust every .local_env (e.g. inside of devc).

# Where the approved manifest of the current dir's .local_env is stored
_local_env_state_file() {
  local id
  id="$(set -o pipefail; pwd -P | command sha256sum)" || return 1
  printf '%s\n' "${XDG_STATE_HOME:-$HOME/.local/state}/local_env/${id%% *}"
}

# The hash of every file in .local_env. Symlinks are followed, so changes of their
# targets are noticed too. Fails if anything can't be hashed, e.g. dangling symlinks.
_local_env_manifest() (
  set -o pipefail
  special="$(command find -L .local_env/ ! -type f ! -type d)" || exit 1
  if [[ -n "$special" ]]; then
    printf '.local_env contains files that cannot be hashed:\n%s\n' "$special" |
      command cat -v >&2
    exit 1
  fi
  command find -L .local_env/ -type f -exec sha256sum {} + | LC_ALL=C command sort
)

# Succeeds if .local_env may be sourced, explains what to do otherwise
_local_env_is_trusted() {
  [[ "${LOCAL_ENV_AUTO_TRUST:-}" == "1" ]] && return 0
  local state_file manifest
  if state_file="$(_local_env_state_file)" && manifest="$(_local_env_manifest)" &&
    [[ -f "$state_file" && "$manifest" == "$(command cat "$state_file")" ]]; then
    return 0
  fi
  echo ".local_env is new or has changed and was not loaded. Review it, then run: trust_local_env" >&2
  return 1
}

# Approve the current content of .local_env
trust_local_env() {
  if [[ ! -d .local_env ]]; then
    echo "No .local_env in $PWD" >&2
    return 1
  fi

  local state_file manifest approved="" reply=""
  state_file="$(_local_env_state_file)" || return 1
  # Taken before asking, so later changes are not approved by accident
  manifest="$(_local_env_manifest)" || return 1
  if [[ -f "$state_file" ]]; then
    approved="$(command cat "$state_file")" || return 1
    if [[ "$manifest" == "$approved" ]]; then
      echo ".local_env is already trusted"
      return 0
    fi
  fi

  echo "Changes since the last approval (-: old, +: new):"
  command diff <(printf '%s\n' "$approved") <(printf '%s\n' "$manifest") |
    command sed -nE 's/^< .?[0-9a-f]{64} ./  - /p; s/^> .?[0-9a-f]{64} ./  + /p' |
    command cat -v
  printf 'Trust %s/.local_env? [y/N] ' "$PWD"
  read -r reply
  if [[ "$reply" != [yY] ]]; then
    echo "Not trusted" >&2
    return 1
  fi

  command mkdir -p "${state_file%/*}" && printf '%s\n' "$manifest" >|"$state_file" || return 1
  echo "Trusted, it is loaded by new shells in this directory"
}

# Not in a function, so declarations in the script aren't local to it
if [[ -f .local_env/activate.sh ]] && _local_env_is_trusted; then
  source .local_env/activate.sh
fi
