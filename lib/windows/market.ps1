# The Market catalog from the command line (ops #1582, atak-terminal #49), Windows engine:
#   takwerx market list              the catalog's plugins for the installed ATAK
#   takwerx market install NAME      one of them, checked, then installed
# The twin of lib/market-catalog.sh and the market_* functions in takwerx; the reasons for each
# check are written there. Same catalog, same order of checks:
#   1. the link is an https://github.com/OWNER/REPO/releases/download/... .apk link
#   2. the download matches the SHA-256 in the catalog (Get-Download)
#   3. the APK is signed by a TAK Product Center plugin-release certificate, read from its v1
#      (jar) signature with .NET (no Java, no Android build tools)
#   4. Android's own installer, told the package name (--pkg), takes the file
# Windows PowerShell 5.1 syntax, ASCII only.

$script:McCatalogBase = 'https://mapdepot.takwerx.org/depot'

# SHA-256 of the two TAK Product Center plugin-release certificates (the Market plugin's
# Signers.java TAK_PLUGIN_CERTS, taken from ATAK's own ACCEPTABLE_KEY_LIST).
$script:McTakCerts = @(
    '33cdcb132a0ef15c93cdc2f7db9751d88772942070741a62e4d9afabcea49316',
    'f24a38057275fcecf67be975ab803d12f75dc23581bef69cba9eb03a15bb8c17'
)

# Get-McCatalog VER DEST: downloads the catalog for ATAK VER. 0 got it, 1 the catalog has no
# list for this ATAK, 3 it did not answer.
function Get-McCatalog([string]$ver, [string]$dest) {
    $old = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
    $code = ''
    try { $code = "$(& curl.exe -sSL --max-time 30 -o $dest -w '%{http_code}' "$($script:McCatalogBase)/$ver.CIV/product.inf" 2>$null)" } finally { $ErrorActionPreference = $old }
    if ($LASTEXITCODE -ne 0) { $code = '000' }
    if ($code -eq '200') {
        if ((Test-Path $dest) -and ((Get-Item $dest).Length -gt 0)) { return 0 }
        return 3
    }
    Remove-Item $dest -Force -ErrorAction SilentlyContinue
    if ($code -eq '404' -or $code -eq '410') { return 1 }
    return 3
}

function Test-McPackage([string]$pkg) {
    if ($pkg -cnotmatch '^[A-Za-z][A-Za-z0-9_]*(\.[A-Za-z][A-Za-z0-9_]*)+$') { return $false }
    # ATAK's own row (the catalog carries it too) is the Market plugin's job, not this command's
    if ($pkg -ceq 'com.atakmap.app' -or $pkg.StartsWith('com.atakmap.app.', [StringComparison]::Ordinal)) { return $false }
    return $true
}

function Test-McUrl([string]$url) {
    if ($url -cnotmatch '^https://github\.com/[A-Za-z0-9._-]+/[A-Za-z0-9._-]+/releases/download/[A-Za-z0-9._%+-]+/[A-Za-z0-9._%+-]+\.apk$') { return $false }
    if ($url.Contains('..')) { return $false }
    return $true
}

function Get-McNorm([string]$s) { return ($s.ToLowerInvariant() -replace '[^a-z0-9]', '') }

# Get-McRows VER FILE: the installable plugin rows for ATAK VER, as objects with Label, Package,
# Version, Url, Sha, Size. A row is left out when it is not for exactly this ATAK, is not an
# Android plugin, has fewer than 12 fields, or its package, link or hash is not acceptable.
function Get-McRows([string]$ver, [string]$file) {
    $api = "com.atakmap.app@$ver.CIV"
    $rows = @()
    foreach ($line in [System.IO.File]::ReadAllLines($file)) {
        if ($line.StartsWith('#')) { continue }
        $f = $line.Split(',')
        if ($f.Count -lt 12) { continue }
        if ($f[0] -ine 'Android' -or $f[1] -ine 'plugin' -or $f[11] -cne $api) { continue }
        $label = $f[3].Replace('\u002c', ',')
        $sha = $f[9].ToLowerInvariant()
        if (-not $label -or -not (Test-McPackage $f[2]) -or -not (Test-McUrl $f[6]) -or $sha -cnotmatch '^[0-9a-f]{64}$') { continue }
        $size = ''
        if ($f.Count -ge 13) { $size = $f[12] }
        $rows += [pscustomobject]@{ Label = $label; Package = $f[2]; Version = ($f[4] -split ' ')[0]; Url = $f[6]; Sha = $sha; Size = $size }
    }
    return $rows
}

# Select-McRows ROWS NAME: the rows whose label or package is NAME (ignoring case and spacing).
function Select-McRows($rows, [string]$name) {
    $want = Get-McNorm $name
    if (-not $want) { return @() }
    return @($rows | Where-Object { (Get-McNorm $_.Label) -ceq $want -or (Get-McNorm $_.Package) -ceq $want })
}

# Compare-McVersion A B: 'newer', 'same' or 'older' (A against B) from the leading dotted
# numbers ("0.9 (ab12) - [5.8.0]" is 0.9), or $null when either has none.
function Compare-McVersion([string]$a, [string]$b) {
    $x = $null; $y = $null
    if ($a -match '^\s*v?(\d+(\.\d+)*)') { $x = $Matches[1].Split('.') } else { return $null }
    if ($b -match '^\s*v?(\d+(\.\d+)*)') { $y = $Matches[1].Split('.') } else { return $null }
    $n = [Math]::Max($x.Count, $y.Count)
    for ($i = 0; $i -lt $n; $i++) {
        $p = [decimal]0; $q = [decimal]0
        if ($i -lt $x.Count) { $p = [decimal]$x[$i] }
        if ($i -lt $y.Count) { $q = [decimal]$y[$i] }
        if ($p -gt $q) { return 'newer' }
        if ($p -lt $q) { return 'older' }
    }
    return 'same'
}

function Get-McSha256Base64([byte[]]$bytes) {
    $h = [System.Security.Cryptography.SHA256]::Create()
    try { return [Convert]::ToBase64String($h.ComputeHash($bytes)) } finally { $h.Dispose() }
}

function Read-McEntry($entry) {
    $s = $entry.Open()
    try {
        $ms = New-Object System.IO.MemoryStream
        try { $s.CopyTo($ms); return , $ms.ToArray() } finally { $ms.Dispose() }
    } finally { $s.Dispose() }
}

# Test-McApkSigned APK: '' when the APK's jar signature is whole and its certificate is one of
# $script:McTakCerts, else one plain reason. It never passes by default. The steps are those of
# mc_apk_signed_by_tak in lib/market-catalog.sh: (a) one .SF, one block, no file name twice;
# (b) the block signs the .SF and holds exactly one certificate; (c) its SHA-256 is pinned;
# (d) the .SF holds the SHA-256 of META-INF/MANIFEST.MF; (e) every file is in the manifest and
# hashes to it. Together: the contents are exactly what the TAK Product Center signed.
function Test-McApkSigned([string]$apk) {
    if (-not (Test-Path -LiteralPath $apk)) { return 'the plugin file is missing' }
    try {
        Add-Type -AssemblyName System.IO.Compression.FileSystem -ErrorAction Stop
        try { Add-Type -AssemblyName System.Security -ErrorAction Stop } catch { }
    } catch { return 'this computer cannot read zip files from PowerShell, so the plugin signature cannot be checked' }
    $zip = $null
    try {
        try { $zip = [System.IO.Compression.ZipFile]::OpenRead((Resolve-Path -LiteralPath $apk).Path) } catch { return 'the plugin file is not a readable zip' }
        $names = @($zip.Entries | ForEach-Object { $_.FullName })
        $seen = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::Ordinal)
        foreach ($nm in $names) { if (-not $seen.Add($nm)) { return 'the plugin file lists one file name twice' } }
        # (a)
        $sfNames = @($names | Where-Object { $_ -cmatch '^META-INF/[^/]+\.SF$' })
        if ($sfNames.Count -ne 1) { return 'the plugin has no single jar signature' }
        $sfName = $sfNames[0]
        $base = $sfName.Substring(0, $sfName.Length - 3)
        $blkNames = @($names | Where-Object { $_ -ceq "$base.RSA" -or $_ -ceq "$base.DSA" -or $_ -ceq "$base.EC" })
        if ($blkNames.Count -ne 1) { return 'the plugin has no single signature block' }
        $blkName = $blkNames[0]
        $sfBytes = $null; $blkBytes = $null; $mfBytes = $null
        foreach ($e in $zip.Entries) {
            if ($e.FullName -ceq $sfName) { $sfBytes = Read-McEntry $e }
            elseif ($e.FullName -ceq $blkName) { $blkBytes = Read-McEntry $e }
            elseif ($e.FullName -ceq 'META-INF/MANIFEST.MF') { $mfBytes = Read-McEntry $e }
        }
        if ($null -eq $sfBytes -or $null -eq $blkBytes) { return "could not read the plugin's signature files" }
        # (b)
        $cms = $null
        try {
            $ci = New-Object System.Security.Cryptography.Pkcs.ContentInfo -ArgumentList (, $sfBytes)
            $cms = New-Object System.Security.Cryptography.Pkcs.SignedCms -ArgumentList $ci, $true
            $cms.Decode($blkBytes)
            $cms.CheckSignature($true)
        } catch { return "the plugin's signature does not match its signature file" }
        if ($cms.Certificates.Count -ne 1 -or $cms.SignerInfos.Count -ne 1) { return "the plugin's signature does not hold exactly one certificate" }
        # (c)
        $h = [System.Security.Cryptography.SHA256]::Create()
        try { $fp = (($h.ComputeHash($cms.Certificates[0].RawData) | ForEach-Object { $_.ToString('x2') }) -join '') } finally { $h.Dispose() }
        if ($script:McTakCerts -cnotcontains $fp) { return 'the plugin is not signed by the TAK Product Center' }
        # (d)
        if ($null -eq $mfBytes) { return "the plugin's manifest was changed after it was signed" }
        $sfText = [System.Text.Encoding]::UTF8.GetString($sfBytes).Replace("`r", '')
        if ($sfText -cmatch '(?m)^SHA-256-Digest-Manifest: *([A-Za-z0-9+/=]+)$') { $sfDigest = $Matches[1] } else { return "the plugin's manifest was changed after it was signed" }
        if ($sfDigest -cne (Get-McSha256Base64 $mfBytes)) { return "the plugin's manifest was changed after it was signed" }
        # (e) a manifest line over 72 bytes continues on the next line, which starts with one space
        $mf = [System.Text.Encoding]::UTF8.GetString($mfBytes).Replace("`r`n", "`n").Replace("`r", "`n").Replace("`n ", '')
        $digests = New-Object 'System.Collections.Generic.Dictionary[string,string]' ([StringComparer]::Ordinal)
        foreach ($sec in ($mf -split "`n`n+")) {
            $nm = $null; $dg = $null
            foreach ($ln in ($sec -split "`n")) {
                if ($ln.StartsWith('Name: ', [StringComparison]::Ordinal)) { $nm = $ln.Substring(6) }
                elseif ($ln.StartsWith('SHA-256-Digest: ', [StringComparison]::Ordinal)) { $dg = $ln.Substring(16).Trim() }
            }
            if ($nm -and $dg) { $digests[$nm] = $dg }
        }
        foreach ($e in $zip.Entries) {
            $nm = $e.FullName
            if ($nm.EndsWith('/') -or $nm -ceq 'META-INF/MANIFEST.MF' -or $nm -ceq $sfName -or $nm -ceq $blkName) { continue }
            $want = $null
            if (-not $digests.TryGetValue($nm, [ref]$want)) { return "the plugin holds a file its signature does not cover ($nm)" }
            $s = $e.Open()
            try {
                $h2 = [System.Security.Cryptography.SHA256]::Create()
                try { $have = [Convert]::ToBase64String($h2.ComputeHash($s)) } finally { $h2.Dispose() }
            } finally { $s.Dispose() }
            if ($have -cne $want) { return "a file in the plugin was changed after it was signed ($nm)" }
        }
        return ''
    } catch {
        return 'the plugin could not be checked: ' + $_.Exception.Message
    } finally {
        if ($zip) { $zip.Dispose() }
    }
}

# ---- list and install ---------------------------------------------------------------------------

function Get-McAtakVersion {
    $v = ''
    if ((Get-AtakVersion) -match '^(\d+\.\d+\.\d+)') { $v = $Matches[1] }
    if (-not $v) { Die 'ATAK is not installed yet. Install it first: takwerx apk' }
    return $v
}

# The rows, or a plain message and exit.
function Get-McRowsOrDie([string]$ver) {
    $tmp = Join-Path ([System.IO.Path]::GetTempPath()) ('takwerx-catalog-' + [guid]::NewGuid().ToString('N'))
    try {
        $rc = Get-McCatalog $ver $tmp
        if ($rc -eq 1) { Die "The Market has no plugin list for ATAK $ver, so nothing can be installed from here" }
        if ($rc -ne 0) { Die 'Could not reach the Market catalog. Check your internet and run the command again' }
        $rows = @(Get-McRows $ver $tmp)
    } finally { Remove-Item $tmp -Force -ErrorAction SilentlyContinue }
    if ($rows.Count -eq 0) { Die "The Market lists no plugins for ATAK $ver" }
    return $rows
}

function Get-McInstalledVersion([string]$pkg) {
    $o = AdbSh 'dumpsys' 'package' $pkg
    if ($o -match '(?m)^\s*versionName=(.*)$') { return $Matches[1].Trim() }
    return ''
}

function Show-MarketList {
    $ver = Get-McAtakVersion
    $rows = @(Get-McRowsOrDie $ver)
    $installed = (AdbSh 'pm' 'list' 'packages') -split "`n" | ForEach-Object { $_.Trim() }
    Write-Host ("Market plugins for ATAK {0} (install one with: takwerx market install NAME)" -f $ver)
    Write-Host ''
    foreach ($r in ($rows | Sort-Object { $_.Label.ToLowerInvariant() })) {
        $mark = ''
        if ($installed -ccontains "package:$($r.Package)") { $mark = '   [installed ' + ((Get-McInstalledVersion $r.Package) -split ' ')[0] + ']' }
        Write-Host ('  {0,-28} {1,-9} {2}{3}' -f $r.Label, $r.Version, $r.Package, $mark)
    }
}

# 0 ATAK has finished its first start, 1 it has not, 2 cannot tell. A plugin installed before
# ATAK's first start is never registered and ATAK skips it (Wait-MarketRegistration).
function Get-AtakFirstRunState {
    if (-not (Enable-AdbRoot)) { return 2 }
    $prefs = "/data/data/$AtakPackage/shared_prefs/${AtakPackage}_preferences.xml"
    $o = AdbSh 'grep' '-c' 'AgreedToEULA.*true' $prefs
    if ($o -match '^[1-9]') { return 0 }
    # No file (root sees every file, so a missing one prints nothing) or no agreement in it
    if ($o -match '^0' -or -not $o) { return 1 }
    return 2
}

# Get-McInstallFailure LABEL OUT: one plain sentence for what adb printed when Android refused the
# plugin (twin of mc_install_failure). A full device, adb's own "Failure [REASON]" line, the Java
# exception line, then the last line that is not a stack frame; never a stack frame.
function Get-McInstallFailure([string]$label, [string]$out) {
    if ($out -match 'not enough space|INSUFFICIENT_STORAGE|No space left|ENOSPC') {
        return 'The Android device is out of space. Free some space and run this again. Nothing was changed'
    }
    $lines = @(($out -split "`n") | ForEach-Object { $_.Trim() } | Where-Object { $_ })
    $pick = @($lines | Where-Object { $_ -match '^Failure \[' }) + @($lines | Where-Object { $_ -match '^[A-Za-z_][A-Za-z0-9_.$]*(Exception|Error)([^A-Za-z0-9_]|$)' }) + @($lines | Where-Object { $_ -notmatch '^at ' } | Select-Object -Last 1)
    $line = [string]($pick | Select-Object -First 1)
    if ($line.Length -gt 200) { $line = $line.Substring(0, 200) }
    return "Android refused ${label}: $line"
}

function Install-MarketPlugin([string]$name) {
    $ver = Get-McAtakVersion
    $rows = @(Get-McRowsOrDie $ver)
    $hits = @(Select-McRows $rows $name)
    if ($hits.Count -eq 0) { Die "No plugin called '$name' in the Market for ATAK $ver. See the names with: takwerx market list" }
    if ($hits.Count -gt 1) {
        Warn "More than one plugin matches '$name':"
        foreach ($h in $hits) { Write-Host ('       {0} ({1})' -f $h.Label, $h.Package) }
        Die "Use the package name, for example: takwerx market install $($hits[0].Package)"
    }
    $r = $hits[0]
    Step "$($r.Label) $($r.Version) for ATAK $ver"
    $installed = (AdbSh 'pm' 'list' 'packages') -split "`n" | ForEach-Object { $_.Trim() }
    if ($installed -ccontains "package:$($r.Package)") {
        $cur = Get-McInstalledVersion $r.Package
        $cmp = Compare-McVersion $r.Version $cur
        if ($cmp -eq 'same') { Ok "$($r.Label) $($r.Version) is already installed"; return }
        if ($cmp -eq 'older') { Ok "$($r.Label) $(($cur -split ' ')[0]) is installed, newer than the Market's $($r.Version); left as it is"; return }
        if ($null -eq $cmp) { Warn "$($r.Label) is installed, but its version ('$cur') cannot be compared with the Market's ($($r.Version)), so it was left as it is"; return }
        Say "$($r.Label) $(($cur -split ' ')[0]) is installed; updating it to $($r.Version)"
    }
    if ((Get-AtakFirstRunState) -eq 1) {
        Die 'ATAK has not finished its first start. Open ATAK, accept its first questions, then run this again. Nothing was installed'
    }
    $apk = Join-Path $script:Cache ("market-{0}.apk" -f $r.Sha)
    Get-Download $r.Url $apk $r.Sha 'the Market catalog lists'
    $why = Test-McApkSigned $apk
    if ($why) {
        Remove-Item $apk -Force -ErrorAction SilentlyContinue
        Die "Refused $($r.Label): $why. The file is deleted and nothing was installed"
    }
    Ok 'Signed by the TAK Product Center, and the file is the one the catalog lists'
    # adb's refusal reason is on stderr, which Adb (Invoke-Quiet) throws away: run it here
    $old = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
    try { $o = & $script:Adb '-s' $script:Serial 'install' '-r' '-g' '--pkg' $r.Package $apk 2>&1 } finally { $ErrorActionPreference = $old }
    $out = ((@($o) | ForEach-Object { "$_" }) -join "`n")
    if ($out -notmatch 'Success') {
        if ($out -match 'UPDATE_INCOMPATIBLE|SIGNATURES_DO_NOT_MATCH') { Die "Android will not replace the $($r.Label) that is installed: it was signed with a different key. Remove it in ATAK's plugin manager first, then run this again" }
        if ($out -match 'VERSION_DOWNGRADE') { Die "Android will not go back to an older $($r.Label). Nothing was changed" }
        Die (Get-McInstallFailure $r.Label $out)
    }
    Ok "$($r.Label) $($r.Version) installed"
    Enable-Plugins
}

# takwerx market [list | install NAME]. Nothing after "market" keeps the old job: install the
# Market plugin itself.
function Invoke-Market($words) {
    $w = @($words)
    if ($w.Count -eq 0) { Invoke-AndroidUp; Install-Market; return }
    if ($w[0] -eq 'list' -and $w.Count -eq 1) { Invoke-AndroidUp; Show-MarketList; return }
    if ($w[0] -eq 'install' -and $w.Count -eq 2 -and $w[1]) { Invoke-AndroidUp; Install-MarketPlugin $w[1]; return }
    Die 'Usage: takwerx market [list | install NAME]'
}
