#!/usr/bin/env bash
# macOS "tested on" note test (ops #2824). Run it the same way CI does:
#   bash .github/ci/test_macos_note.sh
#
# Lima 2.3.2 and scrcpy 5.2 were tried on macOS 26 on Apple silicon only, and Lima's limactl is
# built for macOS 26 (docs/PLATFORM_REFERENCE.md). So on a Mac older than 26 the installer prints
# one plain line that says so and goes on. It never blocks (only macOS older than 13 stops, as before).
# host-macos.sh only defines functions when sourced, so this runs on a Linux CI runner with
# sw_vers, xattr and chmod stubbed. Needs no Mac, no VM and no network.
#   1. macOS 26 and newer: no line
#   2. macOS 15 and 13: the line, and the check goes on (exit 0)
#   3. host_check on 15 prints the line and succeeds; on 26 it is silent about it; on 12 it still stops
#   4. host_doctor on 15 prints the line
#   5. the README says "Tested on macOS 26"
set -uo pipefail

REPO=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
FAILS=0
check() { # check NAME COMMAND...
  local name=$1; shift
  if "$@" >"$WORK/out" 2>&1; then echo "ok   $name"; else echo "FAIL $name"; sed 's/^/       /' "$WORK/out"; FAILS=$((FAILS + 1)); fi
}

export HOME="$WORK/home" TAKWERX_ROOT="$WORK/home/.takwerx"
mkdir -p "$HOME"
LINE="tested on macOS 26 (Apple silicon) only"

# Load the libraries the way ./takwerx does, with uname saying "Apple-silicon Mac" and sw_vers
# answering with the version under test ($MACOS_VER).
load() {
  set -euo pipefail
  uname() { case "${1:-}" in -s) echo Darwin ;; -m) echo arm64 ;; *) command uname "$@" ;; esac; }
  TAKWERX_APP=$REPO; TAKWERX_VERSION=$(cat "$REPO/VERSION")
  # shellcheck source=/dev/null
  . "$REPO/lib/common.sh"
  . "$REPO/lib/host-macos.sh"
  sw_vers() { echo "$MACOS_VER"; }
  xattr() { :; }; chmod() { :; }
}

t_note() { # t_note VERSION WANT(yes|no)
  local out rc
  out=$( ( load; macos_tested_note "$1" ) 2>&1 ); rc=$?
  [ "$rc" -eq 0 ] || { echo "macos_tested_note $1 exited $rc: $out"; return 1; }
  case "$2" in
    yes) case $out in *"$LINE"*) ;; *) echo "macOS $1: expected the line, got: '$out'"; return 1 ;; esac ;;
    no)  [ -z "$out" ] || { echo "macOS $1: expected silence, got: '$out'"; return 1; } ;;
  esac
}
check "macOS 26.0 is silent"            t_note 26.0 no
check "macOS 26.1.2 is silent"          t_note 26.1.2 no
check "macOS 27.0 is silent"            t_note 27.0 no
check "macOS 15.6 prints the line"      t_note 15.6 yes
check "macOS 14.7.1 prints the line"    t_note 14.7.1 yes
check "macOS 13.0 prints the line"      t_note 13.0 yes

t_host_check() { # t_host_check VERSION WANT-LINE(yes|no) WANT-EXIT(0|1)
  local out rc
  out=$( ( MACOS_VER=$1; load; host_check ) 2>&1 ); rc=$?
  if [ "$3" = 0 ] && [ "$rc" -ne 0 ]; then echo "host_check on $1 stopped (exit $rc): $out"; return 1; fi
  if [ "$3" = 1 ] && [ "$rc" -eq 0 ]; then echo "host_check on $1 did not stop: $out"; return 1; fi
  case "$2:$out" in
    yes:*"$LINE"*|no:*"$LINE"*) [ "$2" = yes ] || { echo "host_check on $1 printed the line: $out"; return 1; } ;;
    yes:*) echo "host_check on $1 did not print the line: $out"; return 1 ;;
  esac
}
check "host_check on 15.6 prints the line and goes on"   t_host_check 15.6 yes 0
check "host_check on 26.0 does not print the line"       t_host_check 26.0 no 0
check "host_check on 12.7 still stops"                   t_host_check 12.7 no 1

t_doctor() {
  local out
  out=$( ( MACOS_VER=$1; load; set +e; host_doctor ) 2>&1 )
  case $out in *"$LINE"*) [ "$2" = yes ] || { echo "doctor on $1 printed the line"; return 1; } ;;
               *) [ "$2" = no ] || { echo "doctor on $1 did not print the line: $out"; return 1; } ;; esac
}
check "host_doctor on 15.6 prints the line"   t_doctor 15.6 yes
check "host_doctor on 26.0 is silent about it" t_doctor 26.0 no

t_readme() { grep -q "Tested on macOS 26 only" "$REPO/README.md" || { echo "README does not say 'Tested on macOS 26 only'"; return 1; }; }
check "README says tested on macOS 26 only" t_readme

if [ "$FAILS" -gt 0 ]; then echo "$FAILS check(s) failed"; exit 1; fi
echo "all checks passed"
