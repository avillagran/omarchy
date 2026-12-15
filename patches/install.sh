#!/usr/bin/env bash
# Aggregate installer for the patches from avillagran's open Omarchy pull requests.
# Each patch is a pinned, reversible overlay with its own installer; this script
# downloads each installer, verifies its SHA-256 and runs it.
#
#   install.sh [--check|--uninstall|--list] [patch-id ...]
set -euo pipefail
# Everything runs from main, called on the last line, so bash has read the whole
# script before a child installer can touch stdin when piped from curl.

# Manifest: "id|PR URL|installer URL (pinned to a tag or commit)|sha256 of installer"
# Order matters: install runs top to bottom, uninstall bottom to top.
MANIFEST=(
  "dock-previews|https://github.com/omacom/omarchy/pull/18712|https://raw.githubusercontent.com/avillagran/omarchy-dock/v0.2.2/install.sh|6079e2f446427a8b7e7c5fb26a600a96d5b6a3c7cc1564cfe8f33efbc27f5e73"
  "gliff-perf|https://github.com/omacom/gliff/pull/208|https://raw.githubusercontent.com/avillagran/gliff/gliff-perf-installer-v1/install.sh|197f947cc72d932f4d55239b9d98ba20e7a203bf35b5b9ce88e1742b9bf0fa14"
)

usage() {
  cat >&2 <<USAGE
Usage: install.sh [--check | --uninstall | --list] [patch-id ...]

  (no option)   install the selected patches (default: all)
  --check       check whether the selected patches are installed and supported
  --uninstall   remove the selected patches (reverse order)
  --list        list available patches

Available patch ids:
USAGE
  local entry
  for entry in "${MANIFEST[@]}"; do
    echo "  ${entry%%|*}" >&2
  done
}

die() { echo "error: $*" >&2; exit 1; }

main() {
  mode=install
  mode_set=0
  ids=()
  for arg in "$@"; do
    case "$arg" in
      --check|--uninstall|--list)
        [[ $mode_set -eq 0 ]] || { usage; exit 1; }
        mode=${arg#--}
        mode_set=1
        ;;
      -*) usage; exit 1 ;;
      *) ids+=("$arg") ;;
    esac
  done

  # Validate ids against the manifest.
  for id in "${ids[@]}"; do
    found=0
    for entry in "${MANIFEST[@]}"; do
      [[ "${entry%%|*}" == "$id" ]] && found=1
    done
    [[ $found -eq 1 ]] || { echo "unknown patch id: $id" >&2; usage; exit 1; }
  done

  # Select entries in manifest order (restricted to ids when given).
  selected=()
  for entry in "${MANIFEST[@]}"; do
    id=${entry%%|*}
    if [[ ${#ids[@]} -eq 0 ]]; then
      selected+=("$entry")
    else
      for want in "${ids[@]}"; do
        if [[ "$want" == "$id" ]]; then selected+=("$entry"); break; fi
      done
    fi
  done

  if [[ $mode == list ]]; then
    for entry in "${selected[@]}"; do
      IFS='|' read -r id pr url sha <<<"$entry"
      printf '%s\n  PR:        %s\n  installer: %s\n  sha256:    %s\n' "$id" "$pr" "$url" "$sha"
    done
    exit 0
  fi

  [[ $EUID -ne 0 ]] || die "do not run as root; the patch installers ask for sudo themselves"
  for dep in curl sha256sum; do
    command -v "$dep" >/dev/null 2>&1 || die "missing dependency: $dep"
  done

  if [[ $mode == uninstall ]]; then
    reversed=()
    for ((i = ${#selected[@]} - 1; i >= 0; i--)); do reversed+=("${selected[i]}"); done
    selected=("${reversed[@]}")
  fi

  cache_root="${XDG_CACHE_HOME:-$HOME/.cache}/omarchy-fork-patches"
  mkdir -p "$cache_root"
  workdir=$(mktemp -d "$cache_root/run.XXXXXX")

  child_args=()
  [[ $mode == check ]] && child_args=(--check)
  [[ $mode == uninstall ]] && child_args=(--uninstall)

  done_ids=()
  failed_ids=()
  failed_at=""

  fetch_and_run() {
    local id=$1 url=$2 sha=$3 file
    file="$workdir/$id-install.sh"
    curl -fsSL --proto '=https' --tlsv1.2 -o "$file" "$url" || { echo "$id: download failed" >&2; return 1; }
    if ! printf '%s  %s\n' "$sha" "$file" | sha256sum --check --status; then
      echo "$id: SHA-256 mismatch for $url; refusing to run it" >&2
      return 1
    fi
    echo "==> $id ($mode)"
    bash "$file" "${child_args[@]}"
  }

  for i in "${!selected[@]}"; do
    IFS='|' read -r id pr url sha <<<"${selected[i]}"
    if fetch_and_run "$id" "$url" "$sha"; then
      done_ids+=("$id")
    else
      if [[ $mode == check ]]; then
        failed_ids+=("$id")
      else
        failed_at=$id
        remaining=()
        for ((j = i + 1; j < ${#selected[@]}; j++)); do remaining+=("${selected[j]%%|*}"); done
        echo >&2
        echo "Stopped: '$id' failed." >&2
        echo "Completed ($mode): ${done_ids[*]:-none}" >&2
        echo "Not run:           ${remaining[*]:-none}" >&2
        exit 1
      fi
    fi
  done

  if [[ $mode == check ]]; then
    echo
    echo "Check summary"
    echo "  ok:     ${done_ids[*]:-none}"
    echo "  failed: ${failed_ids[*]:-none}"
    [[ ${#failed_ids[@]} -eq 0 ]] || exit 1
  fi
}

main "$@"
