#!/usr/bin/env python3
"""Encrypted backups of selected Mac data.

Commands through setup.sh: backup creates an image; extract verifies and unpacks it;
restore puts files and preferences back. Normal setup never runs these commands.
"""

import argparse
import datetime
import getpass
import hashlib
import json
import os
import shutil
import subprocess
import sys
import tempfile
from contextlib import contextmanager
from pathlib import Path, PurePosixPath

REPO = Path(__file__).resolve().parent.parent
# Selected paths relative to the current user's home directory.
HOME_PATHS = [
    # Credentials, Git and development tools.
    ".ssh",
    ".kube",
    ".docker",
    ".gitconfig",
    ".gitconfig.local",
    ".wakatime.cfg",
    ".config/gh",
    ".config/fish/fish_variables",
    ".config/fish/functions",
    ".config/raycast",
    ".config/qBittorrent",
    ".claude/settings.json",
    # Local Codex settings and history.
    ".codex/config.toml",
    ".codex/hooks.json",
    ".codex/rules",
    ".codex/skills",
    ".codex/plugins",
    ".codex/memories",
    ".codex/automations",
    ".codex/auth.json",
    ".codex/sessions",
    ".codex/archived_sessions",
    ".codex/history.jsonl",
    ".codex/.codex-global-state.json",
    # Application data and manually prepared exports.
    ".local/share/opencode",
    "Documents/dotfiles-exports",
    "Library/Application Support/com.raycast.macos",
    "Library/Application Support/com.raycast.shared",
    "Library/Application Support/com.tinyapp.TablePlus",
    "Library/Application Support/obs-studio",
    "Library/Application Support/bruno",
    "Library/Application Support/obsidian",
    "Library/Application Support/superwhisper",
    "Library/Application Support/BetterDisplay",
    "Library/Application Support/qBittorrent",
    "Library/Application Support/BraveSoftware/Brave-Browser",
    "Library/Application Support/Google/Chrome",
]
# Close these applications so their databases stay unchanged while copying.
CLOSE_FIRST = [
    "ChatGPT",
    "Codex",
    "Raycast",
    "TablePlus",
    "OBS",
    "Bruno",
    "Obsidian",
    "superwhisper",
    "Brave Browser",
    "Google Chrome",
    "OpenCode",
    "qBittorrent",
]
# Exclude temporary files and reproducible dependencies from the snapshot.
IGNORE = shutil.ignore_patterns(
    "node_modules",
    "__pycache__",
    ".DS_Store",
    "Cache",
    "Caches",
    "Code Cache",
    "GPUCache",
    "SingletonLock",
    "SingletonCookie",
    "SingletonSocket",
)


def safe_path(root, relative):
    """Require the relative path and its parents to stay inside root."""
    rel = PurePosixPath(relative)
    if not relative or rel.is_absolute() or ".." in rel.parts or str(rel) != relative:
        raise ValueError("Unsafe snapshot path: " + relative)
    path = root.joinpath(*rel.parts)
    if root.resolve() not in [path.parent.resolve(), *path.parent.resolve().parents]:
        raise ValueError("Snapshot parent escapes destination: " + relative)
    return path


def copy_item(source, destination):
    """Copy a file, directory or symbolic link without following the link."""
    destination.parent.mkdir(parents=True, exist_ok=True)
    if source.is_symlink():
        destination.symlink_to(os.readlink(source))
    elif source.is_dir():
        shutil.copytree(source, destination, symlinks=True, ignore=IGNORE)
    else:
        shutil.copy2(source, destination)


def index_tree(root):
    """Index directories, links and file SHA-256 hashes for verification."""
    result = {}
    for directory, dirs, files in os.walk(root, followlinks=False):
        for name in sorted(dirs + files):
            path = Path(directory) / name
            rel = path.relative_to(root).as_posix()
            if rel == "index.json":
                continue
            if path.is_symlink():
                result[rel] = {"link": os.readlink(path)}
            elif path.is_file():
                digest = hashlib.sha256()
                with path.open("rb") as stream:
                    for block in iter(lambda: stream.read(1024 * 1024), b""):
                        digest.update(block)
                result[rel] = {"sha256": digest.hexdigest()}
            elif path.is_dir():
                result[rel] = {"directory": True}
            else:
                raise ValueError("Unsupported special file in snapshot: " + rel)
    return result


def verify_snapshot(root):
    """Verify the snapshot inventory, checksums and destination paths."""
    if root.is_symlink():
        raise ValueError("Snapshot root must not be a symlink.")
    index_file = root / "index.json"
    if index_file.is_symlink():
        raise ValueError("Snapshot index must be a regular file.")
    expected = json.loads(index_file.read_text())
    for rel in expected:
        safe_path(root, rel)
    if index_tree(root) != expected:
        raise ValueError("Snapshot checksum/inventory verification failed.")
    for name in ["repository", "home", "preferences", "extras"]:
        if (root / name).is_symlink():
            raise ValueError("Payload directory must not be a symlink: " + name)
    manifest = json.loads((root / "snapshot.json").read_text())
    if manifest.get("format") != 1:
        raise ValueError("Unsupported snapshot format.")
    for rel in manifest["home_paths"]:
        safe_path(root / "home", rel)
    return manifest


def require_closed_apps():
    """Stop if any application listed in CLOSE_FIRST is still running."""
    running = []
    for name in CLOSE_FIRST:
        if (
            subprocess.run(
                ["/usr/bin/pgrep", "-x", name], stdout=subprocess.DEVNULL
            ).returncode
            == 0
        ):
            running.append(name)
    if running:
        raise ValueError("Quit these apps before backup/restore: " + ", ".join(running))


@contextmanager
def mounted_image(image, password, readonly):
    """Mount an encrypted image and detach it after use."""
    mount = Path(tempfile.mkdtemp(prefix="dotfiles-recovery-mount-"))
    attached = False
    detached = False
    try:
        command = [
            "/usr/bin/hdiutil",
            "attach",
            "-nobrowse",
            "-quiet",
            "-stdinpass",
            "-mountpoint",
            str(mount),
        ]
        if readonly:
            command.append("-readonly")
        subprocess.run(
            command + [str(image)], input=password.encode() + b"\0", check=True
        )
        attached = True
        yield mount
    finally:
        if attached:
            detached = (
                subprocess.run(
                    ["/usr/bin/hdiutil", "detach", "-quiet", str(mount)]
                ).returncode
                == 0
            )
            if not detached:
                print(
                    "Eject the recovery volume manually: " + str(mount), file=sys.stderr
                )
        if not attached or detached:
            mount.rmdir()


def write_snapshot(root, repo, user_home, extras, export_preferences=True):
    """Save the repository, selected home data and preferences inside the image."""
    # Include .git, LFS, untracked files and local submodule changes.
    copy_item(repo, root / "repository")
    paths = list(HOME_PATHS)
    paths += [
        p.relative_to(user_home).as_posix()
        for p in (user_home / ".codex").glob("*.sqlite*")
    ]
    copied = []
    for rel in sorted(set(paths)):
        source = safe_path(user_home, rel)
        if source.exists() or source.is_symlink():
            copy_item(source, safe_path(root / "home", rel))
            copied.append(rel)
    extra_records = []
    for number, source in enumerate(extras):
        if not source.exists():
            raise ValueError("Extra backup source is missing: " + str(source))
        rel = f"extras/{number:03d}-{source.name}"
        copy_item(source, root / rel)
        extra_records.append({"source": str(source), "snapshot_path": rel})
    domains = []
    if export_preferences:
        (root / "preferences").mkdir()
        app_domains = {
            a["bundle_id"]
            for a in json.loads((repo / ".config/macos/apps.json").read_text())
        }
        # Keep legacy RunCat preferences when backing up an existing installation.
        app_domains.add("com.kyome.RunCat")
        for domain in sorted(app_domains):
            output = root / "preferences" / (domain + ".plist")
            result = subprocess.run(
                ["/usr/bin/defaults", "export", domain, str(output)],
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
            )
            if result.returncode == 0:
                domains.append(domain)
    manifest = {
        "format": 1,
        "created": datetime.datetime.now(datetime.timezone.utc).isoformat(),
        "source_home": str(user_home),
        "source_repo": str(repo),
        "home_paths": copied,
        "preference_domains": domains,
        "extras": extra_records,
    }
    (root / "snapshot.json").write_text(json.dumps(manifest, indent=2) + "\n")
    (root / "index.json").write_text(json.dumps(index_tree(root), indent=2) + "\n")
    verify_snapshot(root)


def backup(args):
    """Create a new encrypted image containing a verified snapshot."""
    require_closed_apps()
    image = args.image.expanduser().absolute()
    if image.suffix != ".sparseimage" or image.exists():
        raise ValueError("Choose a NEW filename ending in .sparseimage.")
    user_home = Path.home()
    extras = [p.expanduser().resolve() for p in args.extra]
    sources = [REPO] + [user_home / rel for rel in HOME_PATHS] + extras
    for source in sources:
        if image == source or source.resolve() in image.resolve().parents:
            raise ValueError("The backup image cannot be inside a backed-up source.")
    image.parent.mkdir(parents=True, exist_ok=True)
    password = getpass.getpass("New backup passphrase: ")
    if not password or password != getpass.getpass("Confirm passphrase: "):
        raise ValueError("Passphrases are empty or do not match.")
    # Pass the password through stdin, not through command-line arguments.
    subprocess.run(
        [
            "/usr/bin/hdiutil",
            "create",
            "-size",
            args.size,
            "-type",
            "SPARSE",
            "-fs",
            "APFS",
            "-volname",
            "Dotfiles Recovery",
            "-encryption",
            "AES-256",
            "-stdinpass",
            str(image),
        ],
        input=password.encode() + b"\0",
        check=True,
    )
    with mounted_image(image, password, readonly=False) as mount:
        payload = mount / "snapshot"
        payload.mkdir(mode=0o700)
        write_snapshot(payload, REPO, user_home, extras)
    image.chmod(0o600)
    print("Encrypted snapshot created and file checksums verified: " + str(image))
    print("Keep a copy off this Mac and test extraction before erasing it.")


def extract(args):
    """Verify the image and extract it into a new private directory."""
    destination = args.to.expanduser().absolute()
    if destination.exists():
        raise ValueError("Extraction destination must not exist yet.")
    password = getpass.getpass("Backup passphrase: ")
    with mounted_image(
        args.image.expanduser().absolute(), password, readonly=True
    ) as mount:
        payload = mount / "snapshot"
        verify_snapshot(payload)
        destination.mkdir(parents=True, mode=0o700)
        # Copy only the snapshot, excluding the mounted volume's APFS system folders.
        for name in [
            "repository",
            "home",
            "preferences",
            "extras",
            "snapshot.json",
            "index.json",
        ]:
            source = payload / name
            if source.exists():
                copy_item(source, destination / name)
        verify_snapshot(destination)
    print(
        "Verified plaintext snapshot extracted into private directory: "
        + str(destination)
    )
    print(
        "Review it, then use ./setup.sh restore. Secure or remove the plaintext copy afterwards."
    )


def replace_with_backup(source, destination, backup):
    """Restore the previous destination if copying this item fails."""
    had_existing = destination.exists() or destination.is_symlink()
    if had_existing:
        backup.parent.mkdir(parents=True, exist_ok=True)
        shutil.move(str(destination), str(backup))
    try:
        copy_item(source, destination)
    except Exception:
        if destination.is_symlink() or destination.is_file():
            destination.unlink()
        elif destination.exists():
            shutil.rmtree(destination)
        if had_existing:
            shutil.move(str(backup), str(destination))
        raise


def apply(args):
    """Restore a verified snapshot, keeping replaced files in a backup directory."""
    require_closed_apps()
    snapshot = args.snapshot.expanduser().absolute()
    manifest = verify_snapshot(snapshot)
    user_home = Path.home()
    repository = user_home / ".dotfiles"
    # Validate every destination before moving the first file.
    for rel in manifest["home_paths"]:
        safe_path(user_home, rel)
    if repository.resolve() in snapshot.resolve().parents or snapshot == repository:
        raise ValueError("The extracted snapshot must be outside ~/.dotfiles.")
    for domain in manifest["preference_domains"]:
        if "/" in domain or not domain or domain in (".", ".."):
            raise ValueError("Invalid preferences domain.")
    backup_root = (
        user_home
        / ".dotfiles-backup"
        / datetime.datetime.now().strftime("%Y%m%d-%H%M%S-%f-recovery")
    )
    backup_root.mkdir(parents=True, mode=0o700)
    replace_with_backup(snapshot / "repository", repository, backup_root / "repository")
    for rel in manifest["home_paths"]:
        replace_with_backup(
            safe_path(snapshot / "home", rel),
            safe_path(user_home, rel),
            backup_root / "home" / rel,
        )
    for domain in manifest["preference_domains"]:
        original = backup_root / "preferences" / (domain + ".plist")
        original.parent.mkdir(exist_ok=True)
        subprocess.run(
            ["/usr/bin/defaults", "export", domain, str(original)],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )
        subprocess.run(
            [
                "/usr/bin/defaults",
                "import",
                domain,
                str(snapshot / "preferences" / (domain + ".plist")),
            ],
            check=True,
        )
    print(
        "Restored repository, selected home data and preferences. Previous files: "
        + str(backup_root)
    )
    print("Run ~/.dotfiles/setup.sh to recreate links for the new home directory.")
    print(
        "Extras are preserved in the extracted extras/ directory; move projects/media/VM exports deliberately."
    )


def main():
    os.umask(0o077)
    parser = argparse.ArgumentParser(description=__doc__)
    subcommands = parser.add_subparsers(dest="action", required=True)
    backup_parser = subcommands.add_parser("backup")
    backup_parser.add_argument("image", type=Path)
    backup_parser.add_argument(
        "--size",
        default="32g",
        help="Maximum sparse volume capacity; occupied space grows as needed",
    )
    backup_parser.add_argument(
        "--extra",
        action="append",
        type=Path,
        default=[],
        help="Extra closed project/export/vault directory",
    )
    extract_parser = subcommands.add_parser("extract")
    extract_parser.add_argument("image", type=Path)
    extract_parser.add_argument("--to", type=Path, required=True)
    restore_parser = subcommands.add_parser("apply")
    restore_parser.add_argument("snapshot", type=Path)
    args = parser.parse_args()
    actions = {"backup": backup, "extract": extract, "apply": apply}
    try:
        actions[args.action](args)
    except (OSError, ValueError, subprocess.CalledProcessError) as error:
        print("Recovery did not complete: " + str(error), file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
