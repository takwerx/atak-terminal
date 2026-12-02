#!/usr/bin/env bash
# Market list and install test (ops #1582, atak-terminal #49). Run it the same way CI does:
#   bash .github/ci/test_market_catalog.sh
#
# `takwerx market list` and `takwerx market install NAME` read the Market catalog and install one
# plugin. The risks: a bad catalog row installing something that is not a TAK-signed plugin, a good
# plugin refused, a loop that stops after one row, and the old `takwerx market` changing. Every case
# runs the real functions from lib/market-catalog.sh and ./takwerx with a fake curl and a fake adb,
# in a scratch home. Needs no network, no Android and no VM; needs openssl, unzip and python3.
#
# The real TAK-signed plugin in .github/ci/fixtures is Cursorwerx 0.5 for ATAK 5.8.0 (our own,
# takwerx/cursorwerx release v0.5, signed by the TAK Product Center).
#
#   signature check (mc_apk_signed_by_tak)
#    1. the real TAK-signed plugin passes
#    2. one file changed after signing, one file added, the manifest changed, the signature file
#       changed, the signatures removed, a file name twice, a file that is not a zip: each refused
#    3. a plugin signed by someone else (a fresh key) is refused, and the same file passes when that
#       key is pinned (so the refusal is about the key and not about a bad test file)
#   catalog rows and checks
#    4. only Android plugin rows for exactly this ATAK; commas, other ATAK versions, "app" rows
#    5. package, link and version checks; names match ignoring case and spacing
#   `list` and `install`, with a fake adb that reads stdin as the real one does
#    6. list shows every row (not only the first) and marks what is installed
#    7. install by name and by package: adb gets `install -r -g --pkg PACKAGE`
#    8. unknown, ambiguous, ATAK missing, catalog missing, catalog unreachable: said plainly, nothing installed
#    9. the same version installed, or a newer one: left alone. An older one: updated
#   10. a file that does not match the catalog hash, or is signed by someone else: refused, deleted, never installed
#   11. ATAK not past its first start: refused before any download
#   12. Android refuses (other key, downgrade): the reason is said
#   12b. a full device, or a Java exception: plain words, never a stack frame (ops #1658)
#   13. `takwerx market` with no word still installs the Market; list takes no extra word; unknown words are refused
set -uo pipefail

REPO=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
FIX=$REPO/.github/ci/fixtures/cursorwerx-0.5--5.8.0-civ-release.apk
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
FAILS=0
check() { # check NAME COMMAND...
  local name=$1; shift
  if "$@" >"$WORK/out" 2>&1; then echo "ok   $name"; else echo "FAIL $name"; sed 's/^/       /' "$WORK/out"; FAILS=$((FAILS + 1)); fi
}
for t in openssl unzip python3 perl; do command -v "$t" >/dev/null || { echo "need $t"; exit 2; }; done
[ -f "$FIX" ] || { echo "missing fixture $FIX"; exit 2; }

# shellcheck source=/dev/null
. "$REPO/lib/market-catalog.sh"
REAL_PINS=$MC_TAK_PLUGIN_CERTS

# ---- fixtures ---------------------------------------------------------------------------------
mkdir -p "$WORK/fx"
cp "$FIX" "$WORK/fx/real.apk"
python3 -I - "$WORK/fx" <<'EOS'
import sys, zipfile, shutil, hashlib, base64, subprocess, os
d = sys.argv[1]
src = os.path.join(d, 'real.apk')
def rewrite(name, edit):
    """copy real.apk to name, edit(entries: list of [filename, bytes]) may change the list"""
    zi = zipfile.ZipFile(src)
    ents = [[i.filename, zi.read(i.filename)] for i in zi.infolist()]
    edit(ents)
    with zipfile.ZipFile(os.path.join(d, name), 'w', zipfile.ZIP_DEFLATED) as zo:
        for fn, data in ents:
            zo.writestr(fn, data)
def get(ents, fn):
    return next(e for e in ents if e[0] == fn)
rewrite('changed-file.apk', lambda e: get(e, 'classes.dex').__setitem__(1, get(e, 'classes.dex')[1] + b'\0'))
rewrite('extra-file.apk', lambda e: e.append(['classes2.dex', b'dex\n035\0evil']))
rewrite('changed-manifest.apk', lambda e: get(e, 'META-INF/MANIFEST.MF').__setitem__(1, get(e, 'META-INF/MANIFEST.MF')[1] + b'\r\nX-Evil: 1\r\n'))
rewrite('changed-sf.apk', lambda e: get(e, 'META-INF/KEY-ALIA.SF').__setitem__(1, get(e, 'META-INF/KEY-ALIA.SF')[1].replace(b'Created-By: 1.0', b'Created-By: 9.9')))
rewrite('no-sig.apk', lambda e: e.__setitem__(slice(None), [x for x in e if not x[0].startswith('META-INF/KEY-ALIA')]))
rewrite('dup-name.apk', lambda e: e.append(['classes.dex', b'second classes.dex']))

# a plugin signed by someone else: a fresh key, a correct v1 signature (jar manifest, .SF, block)
def sign_apk(out, files, keybase):
    mf = 'Manifest-Version: 1.0\r\nCreated-By: test\r\n\r\n'
    for fn, data in files:
        mf += 'Name: %s\r\nSHA-256-Digest: %s\r\n\r\n' % (fn, base64.b64encode(hashlib.sha256(data).digest()).decode())
    sf = 'Signature-Version: 1.0\r\nCreated-By: test\r\nSHA-256-Digest-Manifest: %s\r\n\r\n' % base64.b64encode(hashlib.sha256(mf.encode()).digest()).decode()
    open(out + '.sf', 'w', newline='').write(sf)
    subprocess.check_call(['openssl', 'smime', '-sign', '-binary', '-outform', 'DER', '-signer', keybase + '.crt', '-inkey', keybase + '.key',
                           '-in', out + '.sf', '-out', out + '.ec'], stderr=subprocess.DEVNULL)
    with zipfile.ZipFile(out, 'w', zipfile.ZIP_DEFLATED) as z:
        for fn, data in files:
            z.writestr(fn, data)
        z.writestr('META-INF/MANIFEST.MF', mf)
        z.writestr('META-INF/SIGN.SF', open(out + '.sf', 'rb').read())
        z.writestr('META-INF/SIGN.EC', open(out + '.ec', 'rb').read())
    for x in ('.sf', '.ec'):
        os.remove(out + x)
k = os.path.join(d, 'someone')
subprocess.check_call(['openssl', 'ecparam', '-name', 'secp384r1', '-genkey', '-noout', '-out', k + '.key'], stderr=subprocess.DEVNULL)
subprocess.check_call(['openssl', 'req', '-new', '-x509', '-key', k + '.key', '-out', k + '.crt', '-days', '30', '-subj', '/CN=Not TAK'], stderr=subprocess.DEVNULL)
files = [('AndroidManifest.xml', b'<manifest/>'), ('classes.dex', b'dex\n035\0'), ('res/a b.png', b'png'), ('res/long' + 'x' * 90 + '.xml', b'long name, wraps in the manifest')]
sign_apk(os.path.join(d, 'foreign.apk'), files, k)
open(os.path.join(d, 'notzip.apk'), 'wb').write(b'this is not a zip file')
EOS
CERT_FP=$(openssl x509 -in "$WORK/fx/someone.crt" -noout -fingerprint -sha256 | sed -E 's/^.*=//' | tr -d ':' | tr '[:upper:]' '[:lower:]')

sig() { mc_apk_signed_by_tak "$WORK/fx/$1"; }
expect_refused() { # expect_refused FILE TEXT
  local o rc=0; o=$(sig "$1") || rc=$?
  [ "$rc" = 1 ] || { echo "$1 was not refused (rc $rc): $o"; return 1; }
  grep -qF "$2" <<<"$o" || { echo "$1 was refused with the wrong reason: $o"; return 1; }
}

t_real_passes() { local o rc=0; o=$(sig real.apk) || rc=$?; [ "$rc" = 0 ] && [ -z "$o" ] || { echo "real TAK-signed plugin refused (rc $rc): $o"; return 1; }; }
check "1. the real TAK-signed plugin passes" t_real_passes

check "2a. a file changed after signing is refused" expect_refused changed-file.apk "changed after it was signed (classes.dex)"
check "2b. a file added after signing is refused" expect_refused extra-file.apk "does not cover (classes2.dex)"
check "2c. a changed manifest is refused" expect_refused changed-manifest.apk "manifest was changed"
check "2d. a changed signature file is refused" expect_refused changed-sf.apk "does not match its signature file"
check "2e. no signature at all is refused" expect_refused no-sig.apk "no single jar signature"
check "2f. one file name twice is refused" expect_refused dup-name.apk "one file name twice"
check "2g. a file that is not a zip is refused" expect_refused notzip.apk "not a readable zip"
check "3a. a plugin signed by someone else is refused" expect_refused foreign.apk "not signed by the TAK Product Center"
t_foreign_pinned() {
  local o rc=0; MC_TAK_PLUGIN_CERTS=$CERT_FP; o=$(sig foreign.apk) || rc=$?
  [ "$rc" = 0 ] || { echo "the test file is bad (it fails even with its own key pinned): $o"; return 1; }
}
check "3b. the same file passes when its key is pinned (the test file is sound)" t_foreign_pinned
t_pins_real() { [ "$MC_TAK_PLUGIN_CERTS" = "$REAL_PINS" ] && grep -qx 33cdcb132a0ef15c93cdc2f7db9751d88772942070741a62e4d9afabcea49316 <<<"$REAL_PINS" && grep -qx f24a38057275fcecf67be975ab803d12f75dc23581bef69cba9eb03a15bb8c17 <<<"$REAL_PINS"; }
MC_TAK_PLUGIN_CERTS=$REAL_PINS
check "3c. the pinned keys are the two TAK Product Center plugin-release keys" t_pins_real

# ---- catalog rows and checks --------------------------------------------------------------------
SHA_R=$(shasum -a 256 "$WORK/fx/real.apk" | cut -d' ' -f1)
SHA_F=$(shasum -a 256 "$WORK/fx/foreign.apk" | cut -d' ' -f1)
GH=https://github.com/takwerx
row() { # row TYPE PACKAGE LABEL VERSION URL SHA ATAK
  # @C@ in a label stands for the catalog's \u002c (a comma written so it does not split the row)
  printf 'Android,%s,%s,%s,%s () - [5.8.0],8005080,%s,icons/x.png,Some\\u002c text,%s,21,com.atakmap.app@%s.CIV,1234\n' "$1" "$2" "$3" "$4" "$5" "$6" "$7" | sed 's/@C@/\\u002c/g'
}
{
  echo '#platform (Android Windows or iOS), type (app or plugin), full package name, display/label, version ...'
  row plugin com.atakmap.android.cursorwerx.plugin Cursorwerx 0.5 "$GH/cursorwerx/releases/download/v0.5/cw.apk" "$SHA_R" 5.8.0
  row plugin com.atakmap.android.traffic.plugin 'Traffic@C@ Live' 0.9 "$GH/traffic/releases/download/v0.9/t.apk" "$SHA_R" 5.8.0
  row plugin com.atakmap.android.old.plugin Old 0.1 "$GH/old/releases/download/v0.1/o.apk" "$SHA_R" 5.7.0
  row app com.atakmap.app.civ ATAK 5.8.0.8 "$GH/atak/releases/download/v1/a.apk" "$SHA_R" 5.8.0
  row plugin com.atakmap.app.civ 'Fake ATAK' 9.9 "$GH/atak/releases/download/v1/a.apk" "$SHA_R" 5.8.0
  row plugin 'bad name' 'Bad Package' 0.1 "$GH/x/releases/download/v1/x.apk" "$SHA_R" 5.8.0
  row plugin com.evil.plugin 'Evil Host' 0.1 "https://evil.example/x.apk" "$SHA_R" 5.8.0
  row plugin com.evil.two 'Evil Path' 0.1 "$GH/x/releases/download/../../x.apk" "$SHA_R" 5.8.0
  row plugin com.evil.three 'Not Apk' 0.1 "$GH/x/releases/download/v1/x.zip" "$SHA_R" 5.8.0
  row plugin 'com.third.party.plugin' 'Third Party' 1.2 "https://github.com/someone/else/releases/download/v1.2/p.apk" "$SHA_R" 5.8.0
} >"$WORK/catalog.inf"

t_rows() {
  local o n; o=$(mc_rows 5.8.0 "$WORK/catalog.inf"); n=$(printf '%s\n' "$o" | wc -l | tr -d ' ')
  [ "$n" = 8 ] || { echo "expected 8 rows for 5.8.0 (every Android plugin row), got $n:"; echo "$o"; return 1; }
  grep -qF 'Traffic, Live|com.atakmap.android.traffic.plugin|0.9|' <<<"$o" || { echo "comma in the label or the version tail not handled:"; echo "$o"; return 1; }
  ! grep -q '^Old|\|^ATAK|' <<<"$o" || { echo "a row for another ATAK or an app row came through:"; echo "$o"; return 1; }
  [ "$(mc_rows 5.7.0 "$WORK/catalog.inf" | wc -l | tr -d ' ')" = 1 ] || { echo "5.7.0 should have only its own row"; return 1; }
  [ -z "$(mc_rows 5.9.0 "$WORK/catalog.inf")" ] || { echo "5.9.0 has rows"; return 1; }
}
check "4. only Android plugin rows for exactly this ATAK, commas and version tail handled" t_rows

t_checks() {
  mc_pkg_ok com.atakmap.android.traffic.plugin || { echo "good package refused"; return 1; }
  mc_pkg_ok com.sartak.plugin || { echo "good third-party package refused"; return 1; }
  ! mc_pkg_ok com.atakmap.app.civ || { echo "ATAK accepted as a plugin"; return 1; }
  ! mc_pkg_ok com.atakmap.app || { echo "mil ATAK accepted as a plugin"; return 1; }
  ! mc_pkg_ok 'bad name' || { echo "package with a space accepted"; return 1; }
  ! mc_pkg_ok '../x' || { echo "path accepted as package"; return 1; }
  mc_url_ok "$GH/traffic/releases/download/v0.9/ATAK-Plugin-Traffic-0.9--5.8.0-civ-release.apk" || { echo "good link refused"; return 1; }
  mc_url_ok https://github.com/RyanR3/SARTAK/releases/download/v2.4/ATAK-Plugin-SARTAK-2.4--5.8.0-civ-release.apk || { echo "third-party GitHub link refused"; return 1; }
  ! mc_url_ok http://github.com/a/b/releases/download/v1/x.apk || { echo "http accepted"; return 1; }
  ! mc_url_ok https://evil.example/a/b/releases/download/v1/x.apk || { echo "other host accepted"; return 1; }
  ! mc_url_ok https://github.com.evil.example/a/b/releases/download/v1/x.apk || { echo "look-alike host accepted"; return 1; }
  ! mc_url_ok "$GH/x/releases/download/../../x.apk" || { echo ".. accepted"; return 1; }
  ! mc_url_ok "$GH/x/releases/download/v1/x.apk?x=1" || { echo "query accepted"; return 1; }
  [ "$(mc_ver_cmp 0.9 0.9)" = same ] && [ "$(mc_ver_cmp 0.10 0.9)" = newer ] && [ "$(mc_ver_cmp 0.9 0.10)" = older ] \
    && [ "$(mc_ver_cmp '1.8 (ab12) - [5.8.0]' '1.8 () - [5.8.0]')" = same ] && [ "$(mc_ver_cmp 1.17 1.9)" = newer ] && [ "$(mc_ver_cmp 1.4.9 1.4)" = newer ] \
    || { echo "version compare wrong"; return 1; }
  ! mc_ver_cmp abc 1.0 >/dev/null || { echo "a version with no number compared"; return 1; }
  local rows; rows=$(mc_rows 5.8.0 "$WORK/catalog.inf")
  [ "$(mc_match "$rows" 'cursor werx' | wc -l | tr -d ' ')" = 1 ] && [ "$(mc_match "$rows" CURSORWERX | wc -l | tr -d ' ')" = 1 ] \
    && [ "$(mc_match "$rows" com.atakmap.android.cursorwerx.plugin | wc -l | tr -d ' ')" = 1 ] || { echo "name matching wrong"; return 1; }
  [ -z "$(mc_match "$rows" cursor)" ] && [ -z "$(mc_match "$rows" '')" ] || { echo "a part of a name matched"; return 1; }
}
check "5. package, link and version checks; names match ignoring case and spacing" t_checks

# ---- list and install -----------------------------------------------------------------------------
mkdir -p "$WORK/bin" "$WORK/home"
cat > "$WORK/bin/curl" <<'EOS'
#!/usr/bin/env bash
out=''; fmt=''; url=''; prev=''
for a in "$@"; do
  case "$prev" in -o) out=$a ;; -w) fmt=$a ;; esac
  case "$a" in http*) url=$a ;; esac
  prev=$a
done
echo "$url" >> "$FAKE_LOG"
case "$url" in
  */product.inf)
    case "${FAKE_CAT:-ok}" in
      ok)   cp "$CATFILE" "$out"; code=200 ;;
      404)  code=404 ;;
      down) exit 7 ;;
    esac
    fmt=${fmt//%\{http_code\}/$code}; printf '%s' "$fmt"; exit 0 ;;
  *foreign*) cp "$FOREIGN" "$out"; exit 0 ;;
  *cw.apk)  cp "${CWFILE:-$REAL}" "$out"; exit 0 ;;
  *.apk)    printf 'garbage' > "$out"; exit 0 ;;
  *) echo "fake curl: unexpected URL $url" >&2; exit 7 ;;
esac
EOS
chmod +x "$WORK/bin/curl"
# A fake adb. Like the real one, `shell` reads stdin: that is what ate the rows of the list.
cat > "$WORK/adb" <<'EOS'
#!/usr/bin/env bash
echo "adb $*" >> "$ADB_LOG"
args=$*
case "$args" in
  *" shell "*) cat >/dev/null ;;
esac
case "$args" in
  *"dumpsys package com.atakmap.app.civ"*) [ "${FAKE_ATAK:-5.8.0.8}" = none ] || echo "    versionName=${FAKE_ATAK:-5.8.0.8} (5ee4f26)" ;;
  *"dumpsys package com.atakmap.android.cursorwerx.plugin"*) echo "    versionName=${FAKE_CW_VER:-0.4} () - [5.8.0]" ;;
  *"dumpsys package"*) echo "    versionName=1.0 () - [5.8.0]" ;;
  *"pm list packages"*) printf 'package:com.atakmap.app.civ\npackage:com.android.systemui\n'; [ -z "${FAKE_CW_VER:-}" ] || echo "package:com.atakmap.android.cursorwerx.plugin"; echo "package:com.atakmap.android.traffic.plugin" ;;
  *"grep -c"*) case "${FAKE_FIRST:-done}" in done) echo 1 ;; none) echo "grep: /data/data/x: No such file or directory" ;; open) echo 0 ;; denied) echo "grep: x: Permission denied" ;; esac ;;
  *" install "*) case "${FAKE_INSTALL:-ok}" in
      ok) echo Success ;;
      other) echo "Failure [INSTALL_FAILED_UPDATE_INCOMPATIBLE: Existing package signatures do not match]"; exit 1 ;;
      down) echo "Failure [INSTALL_FAILED_VERSION_DOWNGRADE: Downgrade detected]"; exit 1 ;;
      full) printf '%s\n' "Performing Streamed Install" "adb: failed to install /x.apk: Exception occurred while executing 'install':" "java.io.IOException: Requested internal only, but not enough space" "	at com.android.server.pm.PackageInstallerSession.commit(PackageInstallerSession.java:1)" "	at android.os.Binder.shellCommand(Binde"; exit 1 ;;
      trace) printf '%s\n' "Performing Streamed Install" "adb: failed to install /x.apk: Exception occurred while executing 'install':" "java.lang.IllegalStateException: session went away" "	at com.android.server.pm.PackageInstallerSession.commit(PackageInstallerSession.java:1)" "	at android.os.Binder.shellCommand(Binde"; exit 1 ;;
      storage) echo "Failure [INSTALL_FAILED_INSUFFICIENT_STORAGE]"; exit 1 ;;
      plain) echo "error: device offline"; exit 1 ;;
    esac ;;
  *) echo ok ;;
esac
EOS
chmod +x "$WORK/adb"
export HOME="$WORK/home" TAKWERX_ROOT="$WORK/home/.takwerx" FAKE_LOG="$WORK/curl.log" ADB_LOG="$WORK/adb.log"
export CATFILE="$WORK/catalog.inf" REAL="$WORK/fx/real.apk" FOREIGN="$WORK/fx/foreign.apk"
export PATH="$WORK/bin:$PATH"

# run_cmd ARGS...: the real `takwerx market ARGS` code. Prints its output; the exit code is its own.
# Its own stdin is /dev/null (the fake adb reads stdin like the real one, and must not wait on this script's).
run_cmd() {
  : > "$ADB_LOG"; : > "$FAKE_LOG"
  ( set -euo pipefail
    # shellcheck disable=SC2034  # the sourced libraries read these
    TAKWERX_APP=$REPO; TAKWERX_VERSION=$(cat "$REPO/VERSION")
    export TAKWERX_VERSION
    # shellcheck source=/dev/null
    . "$REPO/lib/common.sh"
    . "$REPO/lib/market-catalog.sh"
    for f in with_timeout adb_ adb_sh atak_version; do eval "$(grep -E "^$f\(\)" "$REPO/lib/android.sh")"; done
    for f in market_catalog_rows market_rows_or_die market_atak_ver market_list atak_first_run_state market_plugin_install cmd_market; do
      eval "$(awk -v f="$f" '$0 ~ "^"f"\\(\\) \\{" {p=1} p{print} p&&/^}/{exit}' "$REPO/takwerx")"
    done
    export ADB=$WORK/adb ADB_ENDPOINT=fake; mkdir -p "$TAKWERX_CACHE"; rm -f "$TAKWERX_CACHE"/market-*.apk
    alert() { :; }
    android_up() { echo "STUB android_up"; }
    market_install() { echo "STUB market_install"; }
    runtime() { echo "${FAKE_RUNTIME:-redroid}"; }
    emu_plugins_enable() { echo "STUB emu_plugins_enable"; }
    cmd_market "$@" ) </dev/null 2>&1
}
installs() { grep -c ' install ' "$ADB_LOG" || true; }

t_list() {
  local o; o=$(FAKE_CW_VER=0.4 run_cmd list) || { echo "list failed:"; echo "$o"; return 1; }
  [ "$(grep -c 'com\.' <<<"$o")" = 3 ] || { echo "expected 3 plugin lines (the 5.8.0 rows that pass the checks), got:"; echo "$o"; return 1; }
  grep -q 'Cursorwerx .*0.5 .*\[installed 0.4\]' <<<"$o" || { echo "installed mark missing:"; echo "$o"; return 1; }
  grep -q 'Traffic, Live .*\[installed 1.0\]' <<<"$o" || { echo "second row (after an adb call) lost:"; echo "$o"; return 1; }
  grep -q 'Third Party' <<<"$o" || { echo "last row lost:"; echo "$o"; return 1; }
  ! grep -q 'Evil\|Bad Package\|Fake ATAK\|Not Apk\|Old' <<<"$o" || { echo "a row that must not be listed was:"; echo "$o"; return 1; }
  [ "$(installs)" = 0 ] || { echo "list installed something"; return 1; }
}
check "6. list shows every row, marks what is installed, installs nothing" t_list

t_install() {
  local o
  o=$(run_cmd install Cursorwerx) || { echo "install failed:"; echo "$o"; return 1; }
  grep -q 'install -r -g --pkg com.atakmap.android.cursorwerx.plugin ' "$ADB_LOG" || { echo "adb was not called as install -r -g --pkg PACKAGE:"; cat "$ADB_LOG"; echo "$o"; return 1; }
  grep -q 'Cursorwerx 0.5 installed' <<<"$o" || { echo "no success line:"; echo "$o"; return 1; }
  grep -q 'Plugin Manager' <<<"$o" || { echo "no hint for the redroid runtime:"; echo "$o"; return 1; }
  [ "$(installs)" = 1 ] || { echo "installs: $(installs)"; return 1; }
  o=$(run_cmd install com.atakmap.android.cursorwerx.plugin) || { echo "install by package failed:"; echo "$o"; return 1; }
  [ "$(installs)" = 1 ] || { echo "install by package did not install"; return 1; }
  o=$(FAKE_RUNTIME=emulator run_cmd install 'cursor-werx') || { echo "install by loose name failed:"; echo "$o"; return 1; }
  grep -q 'STUB emu_plugins_enable' <<<"$o" || { echo "the emulator runtime was not told to switch the plugin on:"; echo "$o"; return 1; }
}
check "7. install by name and by package: adb install -r -g --pkg; emulator runtime switches it on" t_install

t_refusals() {
  local o rc
  o=$(run_cmd install nosuchthing) && { echo "unknown name did not fail"; return 1; }
  grep -q "No plugin called 'nosuchthing'" <<<"$o" || { echo "wrong message: $o"; return 1; }
  [ "$(installs)" = 0 ] || return 1
  for n in cursor 'evil host' 'bad package' 'fake atak' 'not apk'; do
    o=$(run_cmd install "$n") && { echo "'$n' did not fail"; return 1; }
    [ "$(installs)" = 0 ] || { echo "'$n' installed something"; return 1; }
  done
  o=$(FAKE_ATAK=none run_cmd install Cursorwerx) && { echo "no ATAK did not fail"; return 1; }
  grep -q 'ATAK is not installed yet' <<<"$o" || { echo "wrong message: $o"; return 1; }
  o=$(FAKE_CAT=404 run_cmd install Cursorwerx) && { echo "no catalog did not fail"; return 1; }
  grep -q 'no plugin list for ATAK 5.8.0' <<<"$o" || { echo "wrong message: $o"; return 1; }
  o=$(FAKE_CAT=down run_cmd install Cursorwerx) && { echo "unreachable catalog did not fail"; return 1; }
  grep -q 'Could not reach the Market catalog' <<<"$o" || { echo "wrong message: $o"; return 1; }
  rc=0; o=$(FAKE_CAT=404 run_cmd list) || rc=$?; [ "$rc" != 0 ] || { echo "list with no catalog did not fail"; return 1; }
  [ "$(installs)" = 0 ] || return 1
}
check "8a. unknown name, a part of a name, rows that fail the checks, no ATAK, no catalog: said plainly, nothing installed" t_refusals

t_ambiguous() {
  { cat "$CATFILE"; row plugin com.second.cursorwerx.plugin 'Cursor-Werx' 1.0 "$GH/cw2/releases/download/v1/cw.apk" "$SHA_R" 5.8.0; } > "$WORK/catalog2.inf"
  local o; o=$(CATFILE="$WORK/catalog2.inf" run_cmd install cursorwerx) && { echo "ambiguous name did not fail"; return 1; }
  grep -q 'More than one plugin matches' <<<"$o" && grep -q 'com.second.cursorwerx.plugin' <<<"$o" || { echo "wrong message: $o"; return 1; }
  [ "$(installs)" = 0 ] || { echo "ambiguous name installed something"; return 1; }
  o=$(CATFILE="$WORK/catalog2.inf" run_cmd install com.second.cursorwerx.plugin) || { echo "install by package name did not work: $o"; return 1; }
}
check "8b. two plugins with one name: asks for the package name, installs nothing; the package name works" t_ambiguous

t_versions() {
  local o
  o=$(FAKE_CW_VER=0.5 run_cmd install Cursorwerx) || { echo "same version failed: $o"; return 1; }
  grep -q 'already installed' <<<"$o" && [ "$(installs)" = 0 ] || { echo "same version: should say so and install nothing: $o"; return 1; }
  [ "$(grep -c 'cw.apk' "$FAKE_LOG")" = 0 ] || { echo "same version downloaded the file"; return 1; }
  o=$(FAKE_CW_VER=0.6 run_cmd install Cursorwerx) || { echo "newer installed failed: $o"; return 1; }
  grep -q 'left as it is' <<<"$o" && [ "$(installs)" = 0 ] || { echo "newer installed: should leave it: $o"; return 1; }
  o=$(FAKE_CW_VER=0.4 run_cmd install Cursorwerx) || { echo "older installed failed: $o"; return 1; }
  grep -q 'updating it to 0.5' <<<"$o" && [ "$(installs)" = 1 ] || { echo "older installed: should update: $o"; return 1; }
  o=$(FAKE_CW_VER=weird run_cmd install Cursorwerx) || { echo "unreadable version failed: $o"; return 1; }
  grep -q 'cannot be compared' <<<"$o" && [ "$(installs)" = 0 ] || { echo "unreadable version: should leave it alone: $o"; return 1; }
}
check "9. same or newer version installed: left alone, no download; older: updated" t_versions

t_bad_files() {
  local o
  # the catalog's hash is for another file: refused by the download, nothing reaches adb
  o=$(CWFILE="$WORK/fx/changed-file.apk" run_cmd install Cursorwerx) && { echo "a file that does not match the catalog hash was accepted"; return 1; }
  grep -q 'Refused' <<<"$o" && [ "$(installs)" = 0 ] || { echo "hash mismatch: wrong result: $o"; return 1; }
  ls "$TAKWERX_ROOT/cache"/market-*.apk >/dev/null 2>&1 && { echo "the refused file is still in the cache"; return 1; }
  # the catalog's hash matches, but the file is changed (a hostile catalog row): refused by the signature check
  { cat "$CATFILE"; row plugin com.tampered.plugin Tampered 1.0 "$GH/t/releases/download/v1/cw.apk" "$(shasum -a 256 "$WORK/fx/changed-file.apk" | cut -d' ' -f1)" 5.8.0; } > "$WORK/catalog3.inf"
  o=$(CATFILE="$WORK/catalog3.inf" CWFILE="$WORK/fx/changed-file.apk" run_cmd install Tampered) && { echo "a changed plugin was installed"; return 1; }
  grep -q 'changed after it was signed' <<<"$o" && [ "$(installs)" = 0 ] || { echo "changed plugin: wrong result: $o"; return 1; }
  ls "$TAKWERX_ROOT/cache"/market-*.apk >/dev/null 2>&1 && { echo "the refused file is still in the cache"; return 1; }
  # signed by someone else, hash right
  { cat "$CATFILE"; row plugin com.foreign.plugin Foreign 1.0 "$GH/foreign/releases/download/v1/foreign.apk" "$SHA_F" 5.8.0; } > "$WORK/catalog4.inf"
  o=$(CATFILE="$WORK/catalog4.inf" run_cmd install Foreign) && { echo "a plugin signed by someone else was installed"; return 1; }
  grep -q 'not signed by the TAK Product Center' <<<"$o" && [ "$(installs)" = 0 ] || { echo "foreign plugin: wrong result: $o"; return 1; }
  ls "$TAKWERX_ROOT/cache"/market-*.apk >/dev/null 2>&1 && { echo "the refused file is still in the cache"; return 1; }
  return 0
}
check "10. wrong catalog hash, changed plugin, plugin signed by someone else: refused, deleted, never installed" t_bad_files

t_first_run() {
  local o
  for s in none open; do
    o=$(FAKE_FIRST=$s run_cmd install Cursorwerx) && { echo "ATAK before its first start ($s): install did not fail"; return 1; }
    grep -q 'not finished its first start' <<<"$o" || { echo "($s) wrong message: $o"; return 1; }
    [ "$(installs)" = 0 ] && [ "$(grep -c 'cw.apk' "$FAKE_LOG")" = 0 ] || { echo "($s) it downloaded or installed"; return 1; }
  done
  o=$(FAKE_FIRST=denied run_cmd install Cursorwerx) || { echo "ATAK settings unreadable: should go on: $o"; return 1; }
  [ "$(installs)" = 1 ] || { echo "settings unreadable: did not install"; return 1; }
}
check "11. ATAK not past its first start: refused before any download; settings unreadable: goes on" t_first_run

t_android_refuses() {
  local o
  o=$(FAKE_INSTALL=other run_cmd install Cursorwerx) && { echo "an install Android refused counted as done"; return 1; }
  grep -q 'signed with a different key' <<<"$o" || { echo "wrong message: $o"; return 1; }
  o=$(FAKE_INSTALL=down run_cmd install Cursorwerx) && { echo "a refused downgrade counted as done"; return 1; }
  grep -q 'older Cursorwerx' <<<"$o" || { echo "wrong message: $o"; return 1; }
}
check "12. Android refuses (other key, downgrade): the reason is said and it is not a success" t_android_refuses

# ops #1658: a full device printed "Error: Android refused Comms: <TAB>at android.os.Binder.shellCommand(Binde"
t_android_full() {
  local o
  o=$(FAKE_INSTALL=full run_cmd install Cursorwerx) && { echo "a full device counted as done"; return 1; }
  grep -q 'The Android device is out of space. Free some space and run this again. Nothing was changed' <<<"$o" || { echo "no plain out-of-space message: $o"; return 1; }
  ! grep -q 'Binder\|	at ' <<<"$o" || { echo "a stack frame reached the user: $o"; return 1; }
  o=$(FAKE_INSTALL=storage run_cmd install Cursorwerx) && { echo "INSUFFICIENT_STORAGE counted as done"; return 1; }
  grep -q 'out of space' <<<"$o" || { echo "INSUFFICIENT_STORAGE: no plain message: $o"; return 1; }
  o=$(FAKE_INSTALL=trace run_cmd install Cursorwerx) && { echo "a Java exception counted as done"; return 1; }
  grep -q 'Android refused Cursorwerx: java.lang.IllegalStateException: session went away' <<<"$o" || { echo "the exception line is not shown: $o"; return 1; }
  ! grep -q 'Binder' <<<"$o" || { echo "a stack frame reached the user: $o"; return 1; }
  o=$(FAKE_INSTALL=plain run_cmd install Cursorwerx) && { echo "an adb error counted as done"; return 1; }
  grep -q 'Android refused Cursorwerx: error: device offline' <<<"$o" || { echo "a plain last line was lost: $o"; return 1; }
  [ "$(ls "$TAKWERX_ROOT"/cache/market-*.apk 2>/dev/null | wc -l | tr -d ' ')" = 1 ] || { echo "the cached APK is not kept"; return 1; }
}
check "12b. a full device (and a Java exception) is said in plain words, never as a stack frame; the cached APK stays" t_android_full

t_dispatch() {
  local o
  o=$(run_cmd) || { echo "market with no word failed: $o"; return 1; }
  grep -q 'STUB android_up' <<<"$o" && grep -q 'STUB market_install' <<<"$o" || { echo "market with no word no longer installs the Market: $o"; return 1; }
  [ "$(grep -c 'product.inf' "$FAKE_LOG")" = 0 ] || { echo "market with no word read the catalog"; return 1; }
  for bad in "list extra" "install" "install a b" "bogus" "--list"; do
    # shellcheck disable=SC2086  # the words are the point
    o=$(run_cmd $bad) && { echo "'market $bad' did not fail"; return 1; }
    grep -q 'Usage: takwerx market' <<<"$o" || { echo "'market $bad': no usage line: $o"; return 1; }
    ! grep -q 'STUB market_install' <<<"$o" || { echo "'market $bad' installed the Market"; return 1; }
  done
}
check "13. takwerx market with no word still installs the Market; extra or unknown words are refused" t_dispatch

echo
if [ "$FAILS" -gt 0 ]; then echo "$FAILS check(s) failed"; exit 1; fi
echo "all checks passed"
