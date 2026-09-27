#!/usr/bin/env python3
"""Verify the installation: ./setup.sh check [--before-reset].

Reads the Mac's state and reports OK/FAIL. Does not install packages,
change preferences or remove files. Exit status: 0 for success, 1 for failures.
"""

import argparse
import json
import os
import plistlib
import shutil
import subprocess
import sys
from pathlib import Path
from urllib.parse import unquote, urlparse

REPO = Path(__file__).resolve().parent.parent


def app_identity(path, expected):
    """Compare an installed application's bundle ID with the expected value."""
    try:
        data = plistlib.loads((path / "Contents/Info.plist").read_bytes())
        return data.get("CFBundleIdentifier") == expected
    except (OSError, ValueError):
        return False


def dock_paths(data):
    """Return Dock application paths in their displayed order."""
    paths = []
    for item in data.get("persistent-apps", []):
        file_data = item.get("tile-data", {}).get("file-data", {})
        file_url = file_data.get("_CFURLString", "")
        app_path = unquote(urlparse(file_url).path).rstrip("/")
        paths.append(app_path)
    return paths


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--before-reset",
        action="store_true",
        help="Also fail on unpublished/dirty Git state",
    )
    args = parser.parse_args()
    target = Path(os.environ.get("DOTFILES_TARGET_HOME", str(Path.home())))
    failures = []

    def check(ok, description):
        print(("OK   " if ok else "FAIL ") + description)
        if not ok:
            failures.append(description)

    def command(argv, timeout=60):
        try:
            return subprocess.run(
                argv,
                capture_output=True,
                text=True,
                timeout=timeout,
                env={
                    **os.environ,
                    "HOMEBREW_NO_AUTO_UPDATE": "1",
                    "HOMEBREW_NO_ANALYTICS": "1",
                },
            )
        except (OSError, subprocess.TimeoutExpired):
            return None

    # 1. Brewfile packages and applications with their expected bundle IDs.
    brew = command(
        ["brew", "bundle", "check", "--no-upgrade", "--file", str(REPO / "Brewfile")],
        timeout=120,
    )
    check(
        brew is not None and brew.returncode == 0,
        "All Brewfile dependencies installed (120-second limit)",
    )
    if brew is not None and brew.returncode:
        print((brew.stdout + brew.stderr).strip())

    for app in json.loads((REPO / ".config/macos/apps.json").read_text()):
        check(app_identity(Path(app["path"]), app["bundle_id"]), "App: " + app["path"])
    for name in [
        "fish",
        "git",
        "git-lfs",
        "tmux",
        "mise",
        "curl",
        "eza",
        "gh",
        "lazydocker",
        "codex",
        "tldr",
        "task",
    ]:
        check(shutil.which(name) is not None, "CLI: " + name)

    compose = command(["docker", "compose", "version"])
    check(
        compose is not None and compose.returncode == 0,
        "Docker Compose plugin available",
    )

    # 2. Repository links, Neovim configuration, Ghostty theme and font.
    links = [
        ".curlrc",
        ".gitconfig",
        ".tmux.conf",
        ".config/commandShift.ini",
        ".config/ghostty",
        ".config/git",
        ".config/mise",
        ".config/nvim",
        ".config/fish/config.fish",
        ".config/fish/completions",
        ".config/fish/conf.d",
        ".config/fish/themes",
        ".config/opencode/opencode.json",
        ".config/opencode/tui.json",
        ".local/bin/tailscale",
    ]
    for rel in links:
        destination = target / rel
        source = REPO / rel
        correct_link = (
            destination.is_symlink()
            and destination.exists()
            and destination.resolve() == source.resolve()
        )
        check(correct_link, "Link: " + rel)
    check((REPO / ".config/nvim/init.lua").is_file(), "Neovim configuration available")
    check(
        (REPO / ".config/ghostty/themes/Onedarker").is_file(),
        "Ghostty Onedarker theme available",
    )
    check(
        any(
            (p / "JetBrainsMonoNerdFontMono-Regular.ttf").is_file()
            for p in [target / "Library/Fonts", Path("/Library/Fonts")]
        ),
        "JetBrains Mono Nerd Font Mono installed",
    )
    # 3. Installed mise tools and Rust.
    node = command(["mise", "--cd", str(REPO), "which", "node"])
    check(
        node is not None
        and node.returncode == 0
        and Path(node.stdout.strip()).is_file(),
        "Configured mise Node installed",
    )
    prefix = command(["brew", "--prefix", "rustup"])
    if prefix is not None and prefix.returncode == 0:
        rust = command(
            [
                str(Path(prefix.stdout.strip()) / "bin/rustup"),
                "run",
                "stable",
                "rustc",
                "--version",
            ]
        )
        check(
            rust is not None and rust.returncode == 0, "Rust stable toolchain installed"
        )
    else:
        check(False, "Rust stable toolchain installed")
    # 4. Personal Git identity.
    for key in ["user.name", "user.email"]:
        value = command(
            [
                "git",
                "config",
                "--includes",
                "--file",
                str(target / ".gitconfig"),
                "--get",
                key,
            ]
        )
        check(
            value is not None and value.returncode == 0 and bool(value.stdout.strip()),
            "Git " + key,
        )

    # 5. Dock order and loaded login agents.
    dock_lines = (REPO / ".config/macos/dock.txt").read_text().splitlines()
    expected = [line for line in dock_lines if line and not line.startswith("#")]
    dock = command(["/usr/bin/defaults", "export", "com.apple.dock", "-"])
    try:
        actual = (
            dock_paths(plistlib.loads(dock.stdout.encode()))
            if dock and dock.returncode == 0
            else []
        )
    except ValueError:
        actual = []
    check(actual == expected, "Dock matches screenshot order")
    if os.environ.get("ENABLE_LOGIN_ITEMS", "1") == "1":
        for slug in [
            "alt-tab",
            "raycast",
            "rectangle",
            "mos",
            "orbstack",
            "shottr",
            "barbee",
            "runcat",
            "commandshift",
            "betterdisplay",
        ]:
            agent = command(
                [
                    "/bin/launchctl",
                    "print",
                    f"gui/{os.getuid()}/dev.dotfiles.login.{slug}",
                ]
            )
            check(
                agent is not None and agent.returncode == 0,
                "Loaded login item: " + slug,
            )

    # 6. Optional: check for unsaved changes in dotfiles and the Neovim submodule.
    if args.before_reset:
        for repo in [REPO, REPO / ".config/nvim"]:
            status = command(
                [
                    "git",
                    "-C",
                    str(repo),
                    "status",
                    "--porcelain",
                    "--untracked-files=all",
                ]
            )
            check(
                status is not None
                and status.returncode == 0
                and not status.stdout.strip(),
                "Git working tree saved: " + str(repo),
            )
            ahead = command(
                ["git", "-C", str(repo), "rev-list", "--count", "@{upstream}..HEAD"]
            )
            check(
                ahead is not None
                and ahead.returncode == 0
                and ahead.stdout.strip() == "0",
                "No commits ahead of local upstream ref: " + str(repo),
            )
        print(
            "Remote refs may be stale: fetch before using --before-reset. Verify an off-Mac recovery backup separately."
        )
    print(
        "\nManual: sign-ins, App Store, Input Monitoring/Accessibility, recording/microphone permissions, FileVault as needed."
    )
    print(
        "This check does not prove backups are complete or that macOS permissions have been granted."
    )
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
