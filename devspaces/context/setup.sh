#!/bin/bash -e
# cspell: ignore makecache overlayfs libssh chgrp noplugins newuidmap newgidmap subuid subgid
set -eux pipefail

DIR=$( cd -- "$( dirname -- "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )

dnf install -y -q iptables-nft
dnf --noplugins remove -y -q --noautoremove subscription-manager dnf-plugin-subscription-manager
dnf remove -y -q --noautoremove iptables-legacy iptables-legacy-libs
dnf -y -q makecache
# Skip full `dnf update`: UBI AppStream may ship netavark 3.x before matching
# aardvark-dns (epoch >= 3) is published, which breaks podman/buildah installs.
if ! rpm -q aardvark-dns netavark >/dev/null 2>&1; then
    dnf install -y -q \
        'aardvark-dns-2:1.17.1-1.el9_8' \
        'netavark-2:1.17.2-1.el9'
fi
dnf install -y -q \
    buildah \
    crun \
    dumb-init \
    fuse-overlayfs \
    gcc \
    git \
    git-core \
    libssh-devel \
    ncurses \
    openssh-clients \
    podman \
    "python${PYV}" \
    "python${PYV}-cffi" \
    "python${PYV}-pip" \
    "python${PYV}-pyyaml" \
    "python${PYV}-wheel" \
    skopeo \
    tar \
    util-linux-user \
    which \
    zsh \
    pinentry \
    --exclude container-selinux
dnf -y -q clean all

# Set python3/pip3 alternatives so they work with or without version suffix
alternatives --install /usr/bin/python3 python3 "/usr/bin/python${PYV}" 100
alternatives --set python3 "/usr/bin/python${PYV}"
alternatives --install /usr/bin/pip3 pip3 "/usr/bin/pip${PYV}" 100
alternatives --set pip3 "/usr/bin/pip${PYV}"

"/usr/bin/python${PYV}" -m pip install --only-binary :all: --root-user-action=ignore "$(ls -1 ./*.whl)[server]" -r requirements.txt

ansible-galaxy collection install -r requirements.yml

# Setup for rootless podman with user namespaces (container-in-container)
setcap cap_setuid+ep /usr/bin/newuidmap
setcap cap_setgid+ep /usr/bin/newgidmap
touch /etc/subgid /etc/subuid
chown 0:0 /etc/subgid /etc/subuid
# Remove the base image entries for user
if id user >/dev/null 2>&1
then
  userdel user
  # Reserve the login name user for OpenShift-assigned UIDs.
  if ! useradd -u 1000 -G wheel,root -d /home/user --shell /bin/bash -m developer; then
    echo "ERROR: Failed to create user with UID 1000" >&2
    exit 1
  fi
  usermod -L developer
  chmod 400 /etc/shadow
  chown -R developer /home/user
fi

if [[ "${ENABLE_NOPASSWD_SUDO:-false}" == "true" ]]; then
    echo "%wheel ALL=(ALL) NOPASSWD: ALL" > /etc/sudoers.d/wheel-nopasswd
    chmod 0440 /etc/sudoers.d/wheel-nopasswd
fi

chgrp -R 0 /home && chmod -R g=u /etc/passwd /etc/group /etc/subuid /etc/subgid /home

# Install the colored bash prompt
cp ansible-prompt.sh /etc/profile.d/ansible-prompt.sh
chmod +r /etc/profile.d/ansible-prompt.sh

# Install the entrypoint for rootless podman UID mapping
cp entrypoint.sh /entrypoint.sh
chmod +x /entrypoint.sh

# shellcheck disable=SC1091
source "$DIR/setup-image.sh"
