"""Check Dev Spaces image setup without building the image."""

from __future__ import annotations

from pathlib import Path

import pytest


DEVSPACES = Path(__file__).resolve().parents[4] / "devspaces"


def test_workspace_login() -> None:
    """Reserve user for OpenShift while retaining a local UID 1000 login."""
    setup = (DEVSPACES / "context/setup.sh").read_text(encoding="utf-8")
    assert "userdel user" in setup
    account = next(line for line in setup.splitlines() if "useradd " in line)
    assert "-u 1000 " in account
    assert "-d /home/user " in account
    assert account.split(";")[0].split()[-1] != "user"


@pytest.mark.parametrize("directory", ("/var/lib/dnf", "/var/cache/dnf", "/var/log/dnf"))
def test_dnf_directory(directory: str) -> None:
    """Set group write permissions after the build cache has been unmounted."""
    recipe = (DEVSPACES / "Containerfile").read_text(encoding="utf-8")
    runtime = recipe.split("./setup.sh", 1)[1].split("USER 1000", 1)[0]
    command = next((line for line in runtime.splitlines() if directory in line), "")
    assert command.startswith("RUN install -d -g 0 -m 0775 ")
