#!/usr/bin/env bash
# Entrypoint for the Ansible Dev Spaces container image.
# Sets up the dynamic UID mapping required for rootless podman
# with user namespaces (container-in-container without kubedock).
# cspell: ignore subuid subgid catatonit
set -euo pipefail

if [ ! -d "${HOME}" ]; then
    mkdir -p "${HOME}"
fi

if ! whoami &>/dev/null; then
    if [ -w /etc/passwd ]; then
        echo "${USER_NAME:-user}:x:$(id -u):0:${USER_NAME:-user} user:${HOME}:/bin/bash" >>/etc/passwd
    else
        echo "ERROR: Cannot resolve user and /etc/passwd is not writable" >&2
        exit 1
    fi
fi

USER=$(whoami)
CURRENT_UID=$(id -u)
START_ID=$(( CURRENT_UID + 1 ))

# Ensure user is in the wheel group for NOPASSWD sudo.
# Use a temp file + cat to avoid sed -i which needs a writable /etc directory.
if [ -w /etc/group ] && ! id -nG "$USER" 2>/dev/null | grep -w wheel >/dev/null; then
    _tmp=$(mktemp)
    awk -F: -v u="$USER" '$1=="wheel"{$4=($4==""?u:$4","u)} {print $1":"$2":"$3":"$4}' /etc/group >"$_tmp"
    cat "$_tmp" >/etc/group
    rm -f "$_tmp"
fi

# Derive the available subordinate ID count from the UID namespace mapping
# (same count used for both subuid and subgid).
if [ -r /proc/self/uid_map ]; then
    NAMESPACE_SIZE=$(awk '{end=$1 + $3; if (end > max) max = end} END{print max}' /proc/self/uid_map)
else
    NAMESPACE_SIZE=65536
fi

SUB_ID_COUNT=$(( NAMESPACE_SIZE - START_ID ))
if [ "${SUB_ID_COUNT}" -le 0 ]; then
    echo "ERROR: No subordinate IDs available (uid=${CURRENT_UID}, namespace=${NAMESPACE_SIZE})" >&2
    exit 1
fi

for f in /etc/subuid /etc/subgid; do
    if [ ! -w "$f" ]; then
        echo "ERROR: ${f} is not writable, cannot configure rootless podman" >&2
        exit 1
    fi
done

echo "${USER}:${START_ID}:${SUB_ID_COUNT}" >/etc/subuid
echo "${USER}:${START_ID}:${SUB_ID_COUNT}" >/etc/subgid

# Configure Z shell
if [ ! -f "${HOME}/.zshrc" ]
then
  (echo "HISTFILE=${HOME}/.zsh_history"; echo "HISTSIZE=1000"; echo "SAVEHIST=1000") > "${HOME}/.zshrc"
  (echo "if [ -f \"${PROJECT_SOURCE}/workspace.rc\" ]"; echo "then"; echo "  . \"${PROJECT_SOURCE}/workspace.rc\""; echo "fi") >> "${HOME}/.zshrc"
fi

# Configure Bash shell
if [ ! -f "${HOME}/.bashrc" ]
then
  (echo "if [ -f \"${PROJECT_SOURCE}/workspace.rc\" ]"; echo "then"; echo "  . \"${PROJECT_SOURCE}/workspace.rc\""; echo "fi") > "${HOME}/.bashrc"
fi

exec /usr/libexec/podman/catatonit -- "$@"
