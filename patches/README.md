# Patches from open pull requests

Each entry in the manifest of [`install.sh`](install.sh) is a
pending upstream pull request shipped as a reversible overlay over an installed
Omarchy. Nothing is rebuilt: the overlay replaces a small, known set of files
and can be removed again.

| Patch | PR | Supported Omarchy | Install | Remove |
| --- | --- | --- | --- | --- |
| `dock-previews` | [omacom/omarchy#18712](https://github.com/omacom/omarchy/pull/18712) (live dock window previews, slanted window indicators) | Omarchy 4.5.0, 4.6.0-rc1, quattro (patched when it applies cleanly) | `curl -fsSL https://raw.githubusercontent.com/avillagran/omarchy-dock/v0.2.1/install.sh \| bash` | same command with `\| bash -s -- --uninstall` |
| `gliff-perf` | [omacom/gliff#208](https://github.com/omacom/gliff/pull/208) (server CPU/RAM/idle optimizations, Ivy Bridge i965 VBR QP=16, SSE4.1, Apple Silicon lazy VA-API decode export) | Omarchy with gliff 0.5.0 / 0.5.1 (`x86_64` & `aarch64`) | `curl -fsSL https://raw.githubusercontent.com/avillagran/gliff/gliff-perf-installer-v2/install.sh \| bash` | same command with `\| bash -s -- --uninstall` |

## Aggregate installer

```bash
curl -fsSL https://raw.githubusercontent.com/avillagran/omarchy/quattro/patches/install.sh | bash
```

Options: `--check`, `--uninstall`, `--list`, optionally followed by patch ids
(for example `install.sh --check dock-previews`). Installs run in manifest order,
uninstalls in reverse order. Each installer is downloaded, verified against the
SHA-256 pinned in the manifest, and only then run. The script refuses to run as
root.

## Convention for a patch installer

Every patch installer must:

1. Live in its own repository, installed from a pinned tag or commit (never a
   branch), and verify a pinned SHA-256 of the archive it downloads.
2. Accept exactly one optional argument: `--check` (report status, change
   nothing) or `--uninstall`.
3. Verify the installed Omarchy files by hash, recognize only known versions,
   and refuse unknown versions or locally edited files.
4. Keep backups and roll back automatically if the transaction fails.
5. Ask for sudo only for the transaction itself.
6. Not compile anything.

## Adding a patch

1. Publish the installer in its repository and tag it.
2. Compute the hash: `curl -fsSL <installer URL> | sha256sum`.
3. Append an entry to `MANIFEST` in `install.sh`:
   `id|PR URL|installer URL pinned to a tag or commit|sha256`.
4. Add a row to the table above and to the table in the top-level README.
5. Run `patches/install.sh --list` and `--check <id>`.

Changing a pinned installer means updating its URL and hash in the manifest.
