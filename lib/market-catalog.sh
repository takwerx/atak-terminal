# shellcheck shell=bash
# The Market catalog from the command line (ops #1582, atak-terminal #49):
#   takwerx market list              the catalog's plugins for the installed ATAK
#   takwerx market install NAME      one of them, checked, then installed
#
# Sourced by takwerx. The functions here need no Android: they read the catalog, check a
# row, and check an APK's signature, so CI runs them with a fake curl and real APK fixtures
# (.github/ci/test_market_catalog.sh). The Windows twin is in lib/windows/market.ps1.
#
# The catalog is the same file the Market plugin inside ATAK reads:
#   https://mapdepot.takwerx.org/depot/VERSION.CIV/product.inf
# One row per line, 13 comma-separated fields (a comma inside text is written ,):
#   1 platform, 2 type, 3 package, 4 label, 5 version, 6 revision, 7 APK URL, 8 icon,
#   9 description, 10 SHA-256 of the APK, 11 Android level, 12 ATAK it is built for, 13 size
# Only rows with platform Android, type plugin and field 12 exactly com.atakmap.app@VERSION.CIV
# are used. The catalog also lists third-party plugins hosted on their authors' own GitHub
# accounts, so the APK link is only held to "a GitHub release download", never to our repos.
#
# Trust, same order as the Market plugin (Signers.java, ApkInstaller.java):
#   1. the link is an https://github.com/OWNER/REPO/releases/download/... .apk link
#   2. the download matches the SHA-256 in the catalog (`download`, common.sh)
#   3. the APK is signed by a TAK Product Center plugin-release certificate. The hash only
#      proves the file is the one the catalog lists; this is what stops a bad catalog row
#   4. Android's own installer, told the package name (`--pkg`), takes the file
# Step 3 is made without Java or the Android build tools, which users do not have: the
# APK's v1 (jar) signature is checked with openssl and unzip. See mc_apk_signed_by_tak.

MC_CATALOG_BASE=${MC_CATALOG_BASE:-https://mapdepot.takwerx.org/depot}

# SHA-256 of the two TAK Product Center plugin-release certificates. Copied from the Market
# plugin's Signers.java (TAK_PLUGIN_CERTS), which took them from ATAK's own
# ACCEPTABLE_KEY_LIST. The debug certificate and the bundle-release certificates are left out
# on purpose: every Android developer has the debug key.
MC_TAK_PLUGIN_CERTS="33cdcb132a0ef15c93cdc2f7db9751d88772942070741a62e4d9afabcea49316
f24a38057275fcecf67be975ab803d12f75dc23581bef69cba9eb03a15bb8c17"

# mc_catalog_fetch VERSION DEST: downloads the catalog for ATAK VERSION (like 5.8.0).
# Return codes: 0 got it, 1 the catalog has no list for this ATAK, 3 it did not answer.
mc_catalog_fetch() {
  local ver=$1 dest=$2 code
  code=$(curl -sSL --max-time 30 -o "$dest" -w '%{http_code}' "$MC_CATALOG_BASE/$ver.CIV/product.inf" 2>/dev/null) || code=000
  case "$code" in
    200) head -c 1 "$dest" >/dev/null 2>&1 && [ -s "$dest" ] && return 0; return 3 ;;
    404|410) rm -f "$dest"; return 1 ;;
    *) rm -f "$dest"; return 3 ;;
  esac
}

# mc_rows VERSION FILE: the plugin rows for ATAK VERSION, one per line:
#   label|package|version|url|sha256|size
# A row is skipped when it is not for this ATAK, is not an Android plugin, has fewer than 12
# fields, or has a "|" in a field we print. The label has its , turned back into a comma,
# the version loses the " () - [5.8.0]" tail the catalog adds.
mc_rows() {
  local ver=$1 file=$2
  awk -F, -v api="com.atakmap.app@$ver.CIV" '
    /^#/ { next }
    NF >= 12 && tolower($1) == "android" && tolower($2) == "plugin" && $12 == api {
      label = $4; gsub(/\\u002c/, ",", label)
      v = $5; sub(/ .*/, "", v)
      size = (NF >= 13) ? $13 : ""
      if (index(label, "|") || index($3, "|") || index(v, "|") || index($7, "|") || index($10, "|")) next
      printf "%s|%s|%s|%s|%s|%s\n", label, $3, v, $7, $10, size
    }' "$file"
}

# mc_norm TEXT: lower case, letters and digits only, so "Map Depot", "map-depot" and "mapdepot" match.
mc_norm() { printf '%s' "$1" | tr '[:upper:]' '[:lower:]' | tr -cd 'a-z0-9'; }

# mc_match ROWS NAME: the rows whose label or package is NAME (exactly, ignoring case and spacing).
mc_match() {
  local rows=$1 name=$2 want line label pkg
  want=$(mc_norm "$name")
  [ -n "$want" ] || return 0
  while IFS= read -r line; do
    [ -n "$line" ] || continue
    label=${line%%|*}; pkg=${line#*|}; pkg=${pkg%%|*}
    if [ "$(mc_norm "$label")" = "$want" ] || [ "$(mc_norm "$pkg")" = "$want" ]; then printf '%s\n' "$line"; fi
  done <<<"$rows"
}

# mc_pkg_ok PKG: an Android package name, and not ATAK itself (the catalog also carries ATAK's
# own row, which the Market handles with extra checks that are not here).
mc_pkg_ok() {
  [[ $1 =~ ^[A-Za-z][A-Za-z0-9_]*(\.[A-Za-z][A-Za-z0-9_]*)+$ ]] || return 1
  case "$1" in com.atakmap.app|com.atakmap.app.*) return 1 ;; esac
  return 0
}

# mc_url_ok URL: a GitHub release download of an .apk, nothing else.
mc_url_ok() {
  [[ $1 =~ ^https://github\.com/[A-Za-z0-9._-]+/[A-Za-z0-9._-]+/releases/download/[A-Za-z0-9._%+-]+/[A-Za-z0-9._%+-]+\.apk$ ]] || return 1
  case "$1" in *..*) return 1 ;; esac
  return 0
}

# mc_ver_cmp A B: compares the leading dotted numbers of two version names ("0.9 (ab12) - [5.8.0]"
# is 0.9). Prints newer, same or older (A against B); prints nothing and fails when either has none.
mc_ver_cmp() {
  local a b
  a=$(printf '%s' "$1" | sed -nE 's/^ *v?([0-9]+(\.[0-9]+)*).*/\1/p')
  b=$(printf '%s' "$2" | sed -nE 's/^ *v?([0-9]+(\.[0-9]+)*).*/\1/p')
  [ -n "$a" ] && [ -n "$b" ] || return 1
  awk -v a="$a" -v b="$b" 'BEGIN {
    na = split(a, x, "."); nb = split(b, y, "."); n = (na > nb) ? na : nb
    for (i = 1; i <= n; i++) {
      p = (i <= na) ? x[i] + 0 : 0; q = (i <= nb) ? y[i] + 0 : 0
      if (p > q) { print "newer"; exit }
      if (p < q) { print "older"; exit }
    }
    print "same"
  }'
}

# mc_install_failure LABEL OUTPUT: one plain sentence for what `adb install` printed when Android
# refused the plugin. It never shows a Java stack frame (ops #1658: a full device printed
# "at android.os.Binder.shellCommand(Binde"). In order: a full device, adb's own `Failure [REASON]`
# line, the Java exception line ("java.io.IOException: ..."), then the last line that is not a
# stack frame.
mc_install_failure() {
  local label=$1 out line
  out=$(printf '%s\n' "$2" | tr -d '\r')
  case "$out" in
    *"not enough space"*|*INSUFFICIENT_STORAGE*|*"No space left"*|*ENOSPC*)
      printf 'The Android device is out of space. Free some space and run this again. Nothing was changed'
      return 0 ;;
  esac
  line=$(printf '%s\n' "$out" | grep -m1 -E '^[[:space:]]*Failure \[' || true)
  [ -n "$line" ] || line=$(printf '%s\n' "$out" | grep -m1 -E '^[[:space:]]*[A-Za-z_][A-Za-z0-9_.$]*(Exception|Error)([^A-Za-z0-9_]|$)' || true)
  [ -n "$line" ] || line=$(printf '%s\n' "$out" | grep -v -E '^[[:space:]]*$|^[[:space:]]*at ' | tail -n1)
  line=$(printf '%s' "$line" | sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//' | cut -c1-200)
  printf 'Android refused %s: %s' "$label" "$line"
}

# mc_b64_sha256: the SHA-256 of stdin as base64, the way a jar manifest writes it.
mc_b64_sha256() { openssl dgst -sha256 -binary | base64 | tr -d '\n'; }

# mc_apk_signed_by_tak APK: succeeds only when the APK's jar signature is whole and its
# certificate is one of MC_TAK_PLUGIN_CERTS. On failure it prints one plain reason on stdout
# and returns 1. It never passes by default: a missing tool, an unreadable file or anything
# unexpected is a refusal.
#
# What it checks, in the order Android's own v1 check works:
#   a. exactly one META-INF/X.SF and one signature block (X.RSA, X.DSA or X.EC), and no
#      file name twice in the zip (two files with one name is how a signature gets faked)
#   b. the block signs the .SF file (openssl smime -verify) and holds exactly one certificate
#   c. that certificate's SHA-256 is pinned
#   d. the .SF holds the SHA-256 of META-INF/MANIFEST.MF and it matches
#   e. every file in the zip (except folders, the manifest, the .SF and the block) is in the
#      manifest with its SHA-256, and the file hashes to it
# Together: the file's contents are exactly what the TAK Product Center signed.
# Assumed, not proven here: Android reads the zip the same way unzip does. The catalog hash
# (step 2) and Android's own v2 or v3 check sit on top of this.
mc_apk_signed_by_tak() {
  local apk=$1 tmp names sf blk sfname blkname certpem fp expect have entry want tool
  for tool in openssl unzip base64 awk; do
    command -v "$tool" >/dev/null 2>&1 || { echo "this computer has no '$tool', so the plugin's signature cannot be checked"; return 1; }
  done
  [ -f "$apk" ] || { echo "the plugin file is missing"; return 1; }
  tmp=$(mktemp -d "${TMPDIR:-/tmp}/takwerx-sig.XXXXXX") || { echo "no scratch folder for the signature check"; return 1; }
  names=$tmp/names
  unzip -Z1 "$apk" >"$names" 2>/dev/null || { rm -rf "$tmp"; echo "the plugin file is not a readable zip"; return 1; }

  # a. one .SF, one block, no repeated names. Names that differ only in capitals are two files
  # to Android and to unzip -p (real plugins have them: res/vb.xml and res/VB.xml), so only an
  # exact repeat is refused. Nothing here is extracted to a Mac folder.
  if [ "$(sort "$names" | uniq -d | wc -l | tr -d ' ')" != 0 ]; then
    rm -rf "$tmp"; echo "the plugin file lists one file name twice"; return 1
  fi
  if [ "$(grep -cE '^META-INF/[^/]+\.SF$' "$names")" != 1 ]; then rm -rf "$tmp"; echo "the plugin has no single jar signature"; return 1; fi
  sfname=$(grep -E '^META-INF/[^/]+\.SF$' "$names")
  blkname=$(grep -E "^${sfname%.SF}\.(RSA|DSA|EC)\$" "$names" || true)
  if [ -z "$blkname" ] || [ "$(printf '%s\n' "$blkname" | wc -l | tr -d ' ')" != 1 ]; then
    rm -rf "$tmp"; echo "the plugin has no single signature block"; return 1
  fi
  # unzip reads a name with * ? [ ] or a backslash as a pattern; a real plugin has none
  if grep -qE '[][*?\\]|^-' "$names"; then rm -rf "$tmp"; echo "the plugin has a file name that cannot be checked safely"; return 1; fi
  sf=$tmp/sig.sf; blk=$tmp/sig.blk
  unzip -p "$apk" "$sfname" >"$sf" 2>/dev/null && unzip -p "$apk" "$blkname" >"$blk" 2>/dev/null \
    || { rm -rf "$tmp"; echo "could not read the plugin's signature files"; return 1; }

  # b. the block signs the .SF; one certificate
  if ! openssl smime -verify -inform DER -in "$blk" -content "$sf" -noverify -binary -out /dev/null >/dev/null 2>&1; then
    rm -rf "$tmp"; echo "the plugin's signature does not match its signature file"; return 1
  fi
  certpem=$(openssl pkcs7 -inform DER -in "$blk" -print_certs 2>/dev/null | awk '/-----BEGIN CERTIFICATE-----/{c++} c==1{print} /-----END CERTIFICATE-----/{if(c==1) exit}')
  if [ -z "$certpem" ] || [ "$(openssl pkcs7 -inform DER -in "$blk" -print_certs 2>/dev/null | grep -c 'BEGIN CERTIFICATE')" != 1 ]; then
    rm -rf "$tmp"; echo "the plugin's signature does not hold exactly one certificate"; return 1
  fi

  # c. the certificate is pinned
  fp=$(printf '%s\n' "$certpem" | openssl x509 -noout -fingerprint -sha256 2>/dev/null | sed -E 's/^.*=//' | tr -d ':' | tr '[:upper:]' '[:lower:]')
  if ! printf '%s\n' "$MC_TAK_PLUGIN_CERTS" | grep -qxF "$fp" || [ -z "$fp" ]; then
    rm -rf "$tmp"; echo "the plugin is not signed by the TAK Product Center"; return 1
  fi

  # d. the .SF vouches for the manifest
  expect=$(tr -d '\r' <"$sf" | sed -nE 's/^SHA-256-Digest-Manifest: *([A-Za-z0-9+\/=]+)$/\1/p' | head -n1)
  have=$(unzip -p "$apk" META-INF/MANIFEST.MF 2>/dev/null | mc_b64_sha256)
  if [ -z "$expect" ] || [ "$expect" != "$have" ]; then rm -rf "$tmp"; echo "the plugin's manifest was changed after it was signed"; return 1; fi

  # e. every file is in the manifest and matches. A manifest line longer than 72 bytes continues
  # on the next line, which starts with one space. Each section is "Name:" then its digests.
  unzip -p "$apk" META-INF/MANIFEST.MF 2>/dev/null | tr -d '\r' | awk '
    function flush() { if (name != "" && dig != "") printf "%s\t%s\n", name, dig; name = ""; dig = "" }
    { if (substr($0, 1, 1) == " " && n > 0) line[n] = line[n] substr($0, 2); else line[++n] = $0 }
    END {
      for (i = 1; i <= n; i++) {
        l = line[i]
        if (l == "") { flush(); continue }
        if (index(l, "Name: ") == 1) { flush(); name = substr(l, 7) }
        else if (index(l, "SHA-256-Digest: ") == 1) dig = substr(l, 17)
      }
      flush()
    }' >"$tmp/manifest"
  while IFS= read -r entry; do
    case "$entry" in */|META-INF/MANIFEST.MF|"$sfname"|"$blkname") continue ;; esac
    want=$(awk -F'\t' -v e="$entry" '$1 == e { print $2; exit }' "$tmp/manifest")
    if [ -z "$want" ]; then rm -rf "$tmp"; echo "the plugin holds a file its signature does not cover ($entry)"; return 1; fi
    have=$(unzip -p "$apk" "$entry" 2>/dev/null | mc_b64_sha256)
    if [ "$have" != "$want" ]; then rm -rf "$tmp"; echo "a file in the plugin was changed after it was signed ($entry)"; return 1; fi
  done <"$names"
  rm -rf "$tmp"
  return 0
}
