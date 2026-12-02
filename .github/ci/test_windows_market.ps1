# Market list and install test for the Windows engine (ops #1582, atak-terminal #49). Twin of
# test_market_catalog.sh: the same checks, run against the shipped lib/windows/market.ps1.
#   powershell -File .github/ci/test_windows_market.ps1   (Windows PowerShell 5.1, what users have)
#   pwsh -File .github/ci/test_windows_market.ps1         (PowerShell 7, any OS)
# The signature check reads a real TAK-signed plugin (Cursorwerx 0.5, takwerx/cursorwerx release v0.5)
# and a plugin signed by a throwaway key; the rest runs with a fake adb and a fake curl.exe. Nothing
# touches Android. The point of running it on a real Windows PowerShell 5.1: .NET's SignedCms must
# verify the TAK plugin's ECDSA signature there too.
# ASCII only (Windows PowerShell 5.1 reads a BOM-less file as the ANSI code page).
$ErrorActionPreference = 'Stop'
Set-Location (git rev-parse --show-toplevel)
$fail = 0
$script:Out = New-Object System.Collections.ArrayList
# The test prints through [Console] because Write-Host is replaced below, to capture what the product prints.
function Show([string]$line) { [Console]::Out.WriteLine($line) }
function Check([string]$name, $got, $want) {
    if ("$got" -ceq "$want") { Show "ok   $name" } else { Show "::error::FAIL $name : got '$got', want '$want'"; $script:fail++ }
}
function CheckTrue([string]$name, [bool]$cond, [string]$detail = '') {
    if ($cond) { Show "ok   $name" } else { Show "::error::FAIL $name $detail"; $script:fail++ }
}

$REAL = (Resolve-Path '.github/ci/fixtures/cursorwerx-0.5--5.8.0-civ-release.apk').Path
$FOREIGN = (Resolve-Path '.github/ci/fixtures/foreign-signed.apk').Path
$FOREIGN_FP = 'eefa1e7f186f9c8b158d61784fcc1d4add434da71a7924dc69f97e93a65306df'
$tmp = Join-Path ([System.IO.Path]::GetTempPath()) ('takwerx-market-test-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $tmp | Out-Null

# The functions under test, and the stubs they call in the product.
function Die([string]$m) { throw "DIE: $m" }
function Step([string]$m) { [void]$script:Out.Add("STEP $m") }
function Ok([string]$m) { [void]$script:Out.Add("OK $m") }
function Say([string]$m) { [void]$script:Out.Add("SAY $m") }
function Warn([string]$m) { [void]$script:Out.Add("WARN $m") }
function Write-Host { param([Parameter(ValueFromRemainingArguments = $true)]$a) [void]$script:Out.Add("HOST " + ($a -join ' ')) }
. ./lib/windows/market.ps1

# ---- 1. the signature check on real files ----------------------------------------------------------
Check '1. the real TAK-signed plugin passes' (Test-McApkSigned $REAL) ''
Check '3a. a plugin signed by someone else is refused' (Test-McApkSigned $FOREIGN) 'the plugin is not signed by the TAK Product Center'
$pins = $script:McTakCerts
$script:McTakCerts = @($FOREIGN_FP)
Check '3b. the same file passes when its key is pinned (the test file is sound)' (Test-McApkSigned $FOREIGN) ''
$script:McTakCerts = $pins
CheckTrue '3c. the pinned keys are the two TAK Product Center plugin-release keys' (($pins.Count -eq 2) -and ($pins -ccontains '33cdcb132a0ef15c93cdc2f7db9751d88772942070741a62e4d9afabcea49316') -and ($pins -ccontains 'f24a38057275fcecf67be975ab803d12f75dc23581bef69cba9eb03a15bb8c17'))

Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
function New-Variant([string]$name, [scriptblock]$edit) {
    $dest = Join-Path $tmp $name
    Copy-Item $REAL $dest
    $z = [System.IO.Compression.ZipFile]::Open($dest, [System.IO.Compression.ZipArchiveMode]::Update)
    try { & $edit $z } finally { $z.Dispose() }
    return $dest
}
function Set-Entry($z, [string]$name, [byte[]]$bytes) {
    $old = $z.GetEntry($name); if ($old) { $old.Delete() }
    $e = $z.CreateEntry($name); $s = $e.Open(); try { $s.Write($bytes, 0, $bytes.Length) } finally { $s.Dispose() }
}
function Get-EntryBytes($z, [string]$name) {
    $s = $z.GetEntry($name).Open(); $ms = New-Object System.IO.MemoryStream
    try { $s.CopyTo($ms); return , $ms.ToArray() } finally { $s.Dispose(); $ms.Dispose() }
}
$v = New-Variant 'changed-file.apk' { param($z) $b = Get-EntryBytes $z 'classes.dex'; Set-Entry $z 'classes.dex' ([byte[]]($b + [byte[]]@(0))) }
Check '2a. a file changed after signing is refused' (Test-McApkSigned $v) 'a file in the plugin was changed after it was signed (classes.dex)'
$v = New-Variant 'extra-file.apk' { param($z) Set-Entry $z 'classes2.dex' ([System.Text.Encoding]::ASCII.GetBytes('dex 035 evil')) }
Check '2b. a file added after signing is refused' (Test-McApkSigned $v) 'the plugin holds a file its signature does not cover (classes2.dex)'
$v = New-Variant 'changed-manifest.apk' { param($z) $b = Get-EntryBytes $z 'META-INF/MANIFEST.MF'; Set-Entry $z 'META-INF/MANIFEST.MF' ([byte[]]($b + [System.Text.Encoding]::ASCII.GetBytes("X-Evil: 1`r`n"))) }
Check '2c. a changed manifest is refused' (Test-McApkSigned $v) "the plugin's manifest was changed after it was signed"
$v = New-Variant 'changed-sf.apk' { param($z) $t = [System.Text.Encoding]::ASCII.GetString((Get-EntryBytes $z 'META-INF/KEY-ALIA.SF')).Replace('Created-By: 1.0', 'Created-By: 9.9'); Set-Entry $z 'META-INF/KEY-ALIA.SF' ([System.Text.Encoding]::ASCII.GetBytes($t)) }
Check '2d. a changed signature file is refused' (Test-McApkSigned $v) "the plugin's signature does not match its signature file"
$v = New-Variant 'no-sig.apk' { param($z) $z.GetEntry('META-INF/KEY-ALIA.SF').Delete(); $z.GetEntry('META-INF/KEY-ALIA.EC').Delete() }
Check '2e. no signature at all is refused' (Test-McApkSigned $v) 'the plugin has no single jar signature'
$nz = Join-Path $tmp 'notzip.apk'; [System.IO.File]::WriteAllText($nz, 'this is not a zip file')
Check '2g. a file that is not a zip is refused' (Test-McApkSigned $nz) 'the plugin file is not a readable zip'
Check '2h. a missing file is refused' (Test-McApkSigned (Join-Path $tmp 'nothing.apk')) 'the plugin file is missing'

# ---- 4/5. catalog rows and checks ----------------------------------------------------------------
$sha = (Get-FileHash -Algorithm SHA256 -Path $REAL).Hash.ToLowerInvariant()
$shaF = (Get-FileHash -Algorithm SHA256 -Path $FOREIGN).Hash.ToLowerInvariant()
$GH = 'https://github.com/takwerx'
function Row([string]$type, [string]$pkg, [string]$label, [string]$ver, [string]$url, [string]$h, [string]$atak) {
    # single quotes: PowerShell reads a backslash-u002c in a double-quoted string as a comma, and the catalog's text must stay as written
    return ('Android,{0},{1},{2},{3} () - [5.8.0],8005080,{4},icons/x.png,Some\u002c text,{5},21,com.atakmap.app@{6}.CIV,1234' -f $type, $pkg, $label.Replace('@C@', '\u002c'), $ver, $url, $h, $atak)
}
$catLines = @('#platform (Android Windows or iOS), type (app or plugin), full package name, display/label, version ...')
$catLines += Row 'plugin' 'com.atakmap.android.cursorwerx.plugin' 'Cursorwerx' '0.5' "$GH/cursorwerx/releases/download/v0.5/cw.apk" $sha '5.8.0'
$catLines += Row 'plugin' 'com.atakmap.android.traffic.plugin' 'Traffic@C@ Live' '0.9' "$GH/traffic/releases/download/v0.9/t.apk" $sha '5.8.0'
$catLines += Row 'plugin' 'com.atakmap.android.old.plugin' 'Old' '0.1' "$GH/old/releases/download/v0.1/o.apk" $sha '5.7.0'
$catLines += Row 'app' 'com.atakmap.app.civ' 'ATAK' '5.8.0.8' "$GH/atak/releases/download/v1/a.apk" $sha '5.8.0'
$catLines += Row 'plugin' 'com.atakmap.app.civ' 'Fake ATAK' '9.9' "$GH/atak/releases/download/v1/a.apk" $sha '5.8.0'
$catLines += Row 'plugin' 'bad name' 'Bad Package' '0.1' "$GH/x/releases/download/v1/x.apk" $sha '5.8.0'
$catLines += Row 'plugin' 'com.evil.plugin' 'Evil Host' '0.1' 'https://evil.example/x.apk' $sha '5.8.0'
$catLines += Row 'plugin' 'com.evil.two' 'Evil Path' '0.1' "$GH/x/releases/download/../../x.apk" $sha '5.8.0'
$catLines += Row 'plugin' 'com.evil.three' 'Not Apk' '0.1' "$GH/x/releases/download/v1/x.zip" $sha '5.8.0'
$catLines += Row 'plugin' 'com.evil.four' 'Short Hash' '0.1' "$GH/x/releases/download/v1/x.apk" 'abc123' '5.8.0'
$catLines += Row 'plugin' 'com.third.party.plugin' 'Third Party' '1.2' 'https://github.com/someone/else/releases/download/v1.2/p.apk' $sha '5.8.0'
$catLines += Row 'plugin' 'com.foreign.plugin' 'Foreign' '1.0' "$GH/foreign/releases/download/v1/foreign.apk" $shaF '5.8.0'
$cat = Join-Path $tmp 'catalog.inf'
[System.IO.File]::WriteAllLines($cat, $catLines)
$rows = @(Get-McRows '5.8.0' $cat)
Check '4a. only the plugin rows that pass the checks, for exactly this ATAK' (($rows | ForEach-Object { $_.Label } | Sort-Object) -join ',') 'Cursorwerx,Foreign,Third Party,Traffic, Live'
Check '4b. the catalog comma and the version tail are handled' (($rows | Where-Object { $_.Package -eq 'com.atakmap.android.traffic.plugin' }).Version) '0.9'
Check '4c. another ATAK has only its own row' (@(Get-McRows '5.7.0' $cat | ForEach-Object { $_.Label }) -join ',') 'Old'
Check '4d. an ATAK with no rows has none' (@(Get-McRows '5.9.0' $cat).Count) '0'
CheckTrue '5a. package checks' ((Test-McPackage 'com.atakmap.android.traffic.plugin') -and (Test-McPackage 'com.sartak.plugin') -and -not (Test-McPackage 'com.atakmap.app.civ') -and -not (Test-McPackage 'com.atakmap.app') -and -not (Test-McPackage 'bad name') -and -not (Test-McPackage '../x'))
CheckTrue '5b. link checks' ((Test-McUrl "$GH/traffic/releases/download/v0.9/ATAK-Plugin-Traffic-0.9--5.8.0-civ-release.apk") -and (Test-McUrl 'https://github.com/RyanR3/SARTAK/releases/download/v2.4/x.apk') -and -not (Test-McUrl 'http://github.com/a/b/releases/download/v1/x.apk') -and -not (Test-McUrl 'https://evil.example/a/b/releases/download/v1/x.apk') -and -not (Test-McUrl 'https://github.com.evil.example/a/b/releases/download/v1/x.apk') -and -not (Test-McUrl "$GH/x/releases/download/../../x.apk") -and -not (Test-McUrl "$GH/x/releases/download/v1/x.apk?x=1"))
CheckTrue '5c. version compare' (((Compare-McVersion '0.9' '0.9') -eq 'same') -and ((Compare-McVersion '0.10' '0.9') -eq 'newer') -and ((Compare-McVersion '0.9' '0.10') -eq 'older') -and ((Compare-McVersion '1.8 (ab12) - [5.8.0]' '1.8 () - [5.8.0]') -eq 'same') -and ((Compare-McVersion '1.17' '1.9') -eq 'newer') -and ((Compare-McVersion '1.4.9' '1.4') -eq 'newer') -and ($null -eq (Compare-McVersion 'abc' '1.0')))
CheckTrue '5d. names match ignoring case and spacing, never by a part' ((@(Select-McRows $rows 'cursor werx').Count -eq 1) -and (@(Select-McRows $rows 'CURSORWERX').Count -eq 1) -and (@(Select-McRows $rows 'com.atakmap.android.cursorwerx.plugin').Count -eq 1) -and (@(Select-McRows $rows 'cursor').Count -eq 0) -and (@(Select-McRows $rows '').Count -eq 0))

# ---- 6-13. list and install, with a fake adb and a fake curl.exe ----------------------------------------
$script:Cache = Join-Path $tmp 'cache'; New-Item -ItemType Directory -Path $script:Cache | Out-Null
$script:AtakPackage = 'com.atakmap.app.civ'
$script:Serial = 'fake'
$adbLog = Join-Path $tmp 'adb.log'
$fakeAdb = Join-Path $tmp 'fake-adb.ps1'
[System.IO.File]::WriteAllText($fakeAdb, @'
Add-Content -Path $env:FAKE_ADB_LOG -Value ($args -join ' ')
switch ($env:FAKE_INSTALL) {
    'other' { Write-Error 'Failure [INSTALL_FAILED_UPDATE_INCOMPATIBLE: Existing package signatures do not match]'; exit 1 }
    'down'  { Write-Error 'Failure [INSTALL_FAILED_VERSION_DOWNGRADE: Downgrade detected]'; exit 1 }
    'full'  { 'Performing Streamed Install'; "adb: failed to install x.apk: Exception occurred while executing 'install':"; 'java.io.IOException: Requested internal only, but not enough space'; "`tat com.android.server.pm.PackageInstallerSession.commit(PackageInstallerSession.java:1)"; "`tat android.os.Binder.shellCommand(Binde"; exit 1 }
    'trace' { 'Performing Streamed Install'; "adb: failed to install x.apk: Exception occurred while executing 'install':"; 'java.lang.IllegalStateException: session went away'; "`tat android.os.Binder.shellCommand(Binde"; exit 1 }
    'storage' { 'Failure [INSTALL_FAILED_INSUFFICIENT_STORAGE]'; exit 1 }
    'plain' { 'error: device offline'; exit 1 }
    default { 'Performing Streamed Install'; 'Success' }
}
'@)
$script:Adb = $fakeAdb
$env:FAKE_ADB_LOG = $adbLog
$script:CatalogFile = $cat
$script:Fake = @{ Atak = '5.8.0.8'; Cw = ''; First = 'done'; Cat = 'ok' }
function Get-AtakVersion { return $script:Fake.Atak }
function Enable-AdbRoot { return $true }
function AdbSh {
    $a = @($args)
    if ($a[0] -eq 'pm') { $o = "package:com.atakmap.app.civ`npackage:com.android.systemui`npackage:com.atakmap.android.traffic.plugin"; if ($script:Fake.Cw) { $o += "`npackage:com.atakmap.android.cursorwerx.plugin" }; return $o }
    if ($a[0] -eq 'dumpsys') { if ($a[2] -eq 'com.atakmap.android.cursorwerx.plugin') { return "    versionName=$($script:Fake.Cw) () - [5.8.0]" } return '    versionName=1.0 () - [5.8.0]' }
    if ($a[0] -eq 'grep') { switch ($script:Fake.First) { 'done' { return '1' } 'open' { return '0' } 'none' { return '' } 'weird' { return 'Permission denied' } } }
    return ''
}
function Invoke-AndroidUp { [void]$script:Out.Add('STUB Invoke-AndroidUp') }
function Install-Market { [void]$script:Out.Add('STUB Install-Market') }
function Enable-Plugins { [void]$script:Out.Add('STUB Enable-Plugins') }
function curl.exe {
    $a = @($args); $o = ''; $url = ''
    for ($i = 0; $i -lt $a.Count; $i++) { if ($a[$i] -eq '-o') { $o = $a[$i + 1] }; if ("$($a[$i])" -like 'http*') { $url = $a[$i] } }
    $global:LASTEXITCODE = 0
    if ($script:Fake.Cat -eq 'down') { $global:LASTEXITCODE = 7; return '' }
    if ($script:Fake.Cat -eq '404') { return '404' }
    Copy-Item $script:CatalogFile $o -Force
    return '200'
}
# Get-Download as the product does it: the file, then the SHA-256 check, then a refusal that deletes it
function Get-Download([string]$url, [string]$dest, [string]$sha256 = '', [string]$from = '') {
    [void]$script:Out.Add("DOWNLOAD $url")
    $src = $REAL
    if ($url -like '*foreign*') { $src = $FOREIGN }
    if ($script:Fake.Serve) { $src = $script:Fake.Serve }
    if ($sha256 -and ((Get-FileHash -Algorithm SHA256 -Path $src).Hash.ToLowerInvariant() -ne $sha256)) { Die "Refused $(Split-Path $dest -Leaf): its SHA-256 is not the one $from" }
    Copy-Item $src $dest -Force
}
function Run([scriptblock]$what) {
    $script:Out.Clear(); Remove-Item $adbLog -Force -ErrorAction SilentlyContinue
    Get-ChildItem $script:Cache -Filter 'market-*.apk' -ErrorAction SilentlyContinue | Remove-Item -Force
    $env:FAKE_INSTALL = ''
    $script:Fake.Remove('Serve')
    $err = ''
    try { & $what } catch { $err = $_.Exception.Message }
    return $err
}
function Out-Text { return (($script:Out | ForEach-Object { "$_" }) -join "`n") }
function Installs { if (Test-Path $adbLog) { return @(Get-Content $adbLog | Where-Object { $_ -match ' install ' }).Count } return 0 }
function Downloads { return @($script:Out | Where-Object { "$_" -like 'DOWNLOAD*' }).Count }

$script:Fake.Cw = '0.4'
$e = Run { Show-MarketList }
$t = Out-Text
CheckTrue '6. list shows every row that passes the checks, marks what is installed, installs nothing' (($e -eq '') -and ($t -match 'Cursorwerx\s+0\.5\s+com\.atakmap\.android\.cursorwerx\.plugin\s+\[installed 0\.4\]') -and ($t -match 'Traffic, Live\s+0\.9\s+.*\[installed 1\.0\]') -and ($t -match 'Third Party') -and ($t -match 'Foreign') -and ($t -notmatch 'Evil|Bad Package|Fake ATAK|Not Apk|Short Hash|\bOld\b') -and ((Installs) -eq 0)) $t

$script:Fake.Cw = ''
$e = Run { Install-MarketPlugin 'Cursorwerx' }
CheckTrue '7a. install by name: adb install -r -g --pkg PACKAGE, then the plugin is switched on' (($e -eq '') -and (Get-Content $adbLog | Where-Object { $_ -match 'install -r -g --pkg com\.atakmap\.android\.cursorwerx\.plugin ' }) -and ((Out-Text) -match 'Cursorwerx 0\.5 installed') -and ((Out-Text) -match 'STUB Enable-Plugins') -and ((Installs) -eq 1)) ($e + (Out-Text))
$e = Run { Install-MarketPlugin 'com.atakmap.android.cursorwerx.plugin' }
CheckTrue '7b. install by package name' (($e -eq '') -and ((Installs) -eq 1)) ($e + (Out-Text))
$e = Run { Install-MarketPlugin 'cursor-werx' }
CheckTrue '7c. install by a loose name' (($e -eq '') -and ((Installs) -eq 1)) ($e + (Out-Text))

$e = Run { Install-MarketPlugin 'nosuchthing' }
CheckTrue '8a. an unknown name is said plainly, nothing installed' (($e -like "*No plugin called 'nosuchthing'*") -and ((Installs) -eq 0)) $e
foreach ($n in 'cursor', 'evil host', 'bad package', 'fake atak', 'not apk', 'short hash') {
    $e = Run { Install-MarketPlugin $n }
    CheckTrue "8b. '$n' is not installable" (($e -like 'DIE: No plugin called*') -and ((Installs) -eq 0)) $e
}
$script:Fake.Atak = ''
$e = Run { Install-MarketPlugin 'Cursorwerx' }
CheckTrue '8c. ATAK missing is said plainly' (($e -like '*ATAK is not installed yet*') -and ((Installs) -eq 0)) $e
$script:Fake.Atak = '5.8.0.8'
$script:Fake.Cat = '404'
$e = Run { Install-MarketPlugin 'Cursorwerx' }
CheckTrue '8d. a catalog with no list for this ATAK is said plainly' (($e -like '*no plugin list for ATAK 5.8.0*') -and ((Installs) -eq 0)) $e
$script:Fake.Cat = 'down'
$e = Run { Install-MarketPlugin 'Cursorwerx' }
CheckTrue '8e. an unreachable catalog is said plainly' (($e -like '*Could not reach the Market catalog*') -and ((Installs) -eq 0)) $e
$script:Fake.Cat = 'ok'

foreach ($case in @(@('0.5', 'already installed', 0), @('0.6', 'left as it is', 0), @('0.4', 'updating it to 0.5', 1), @('weird', 'cannot be compared', 0))) {
    $script:Fake.Cw = $case[0]
    $e = Run { Install-MarketPlugin 'Cursorwerx' }
    CheckTrue "9. installed $($case[0]): $($case[1])" (($e -eq '') -and ((Out-Text) -match [regex]::Escape($case[1])) -and ((Installs) -eq $case[2]) -and (($case[2] -eq 1) -or ((Downloads) -eq 0))) ($e + (Out-Text))
}
$script:Fake.Cw = ''

# 10. a file that does not match the catalog hash; a changed file whose hash the (bad) catalog states; a plugin signed by someone else
$changed = Join-Path $tmp 'changed-file.apk'
$script:Fake.Serve = $changed
$e = Run { $script:Fake.Serve = $changed; Install-MarketPlugin 'Cursorwerx' }
CheckTrue '10a. a file that does not match the catalog hash is refused, never installed' (($e -like '*Refused*') -and ((Installs) -eq 0)) $e
$shaChanged = (Get-FileHash -Algorithm SHA256 -Path $changed).Hash.ToLowerInvariant()
$catLines2 = $catLines + (Row 'plugin' 'com.tampered.plugin' 'Tampered' '1.0' "$GH/t/releases/download/v1/cw.apk" $shaChanged '5.8.0')
$cat2 = Join-Path $tmp 'catalog2.inf'; [System.IO.File]::WriteAllLines($cat2, $catLines2)
$script:CatalogFile = $cat2
$e = Run { $script:Fake.Serve = $changed; Install-MarketPlugin 'Tampered' }
CheckTrue '10b. a changed plugin (hash as the catalog states) is refused and deleted, never installed' (($e -like '*changed after it was signed*') -and ((Installs) -eq 0) -and (@(Get-ChildItem $script:Cache -Filter 'market-*.apk' -ErrorAction SilentlyContinue).Count -eq 0)) $e
$script:CatalogFile = $cat
$e = Run { Install-MarketPlugin 'Foreign' }
CheckTrue '10c. a plugin signed by someone else is refused and deleted, never installed' (($e -like '*not signed by the TAK Product Center*') -and ((Installs) -eq 0) -and (@(Get-ChildItem $script:Cache -Filter 'market-*.apk' -ErrorAction SilentlyContinue).Count -eq 0)) $e

foreach ($s in 'none', 'open') {
    $script:Fake.First = $s
    $e = Run { Install-MarketPlugin 'Cursorwerx' }
    CheckTrue "11a. ATAK before its first start ($s): refused before any download" (($e -like '*not finished its first start*') -and ((Installs) -eq 0) -and ((Downloads) -eq 0)) $e
}
$script:Fake.First = 'weird'
$e = Run { Install-MarketPlugin 'Cursorwerx' }
CheckTrue '11b. ATAK settings unreadable: goes on' (($e -eq '') -and ((Installs) -eq 1)) ($e + (Out-Text))
$script:Fake.First = 'done'

foreach ($c in @(@('other', 'signed with a different key'), @('down', 'older Cursorwerx'))) {
    $e = Run { $env:FAKE_INSTALL = $c[0]; Install-MarketPlugin 'Cursorwerx' }
    CheckTrue "12. Android refuses ($($c[0])): the reason is said, not a success" (($e -like "*$($c[1])*") -and ((Out-Text) -notmatch 'Cursorwerx 0\.5 installed')) $e
}

# ops #1658: a full device printed "Android refused Comms: at android.os.Binder.shellCommand(Binde"
foreach ($c in @(
        @('full', 'The Android device is out of space. Free some space and run this again. Nothing was changed'),
        @('storage', 'The Android device is out of space'),
        @('trace', 'Android refused Cursorwerx: java.lang.IllegalStateException: session went away'),
        @('plain', 'Android refused Cursorwerx: error: device offline'))) {
    $e = Run { $env:FAKE_INSTALL = $c[0]; Install-MarketPlugin 'Cursorwerx' }
    CheckTrue "12b. Android refuses ($($c[0])): plain words, never a stack frame, not a success" (($e -like "*$($c[1])*") -and ($e -notlike '*Binder*') -and ((Out-Text) -notmatch 'Cursorwerx 0\.5 installed')) $e
}
$env:FAKE_INSTALL = ''

$e = Run { Invoke-Market @() }
CheckTrue '13a. market with no word still installs the Market' (($e -eq '') -and ((Out-Text) -match 'STUB Install-Market')) $e
$e = Run { Invoke-Market @('list') }
CheckTrue '13b. market list lists' (($e -eq '') -and ((Out-Text) -match 'Market plugins for ATAK 5\.8\.0')) $e
foreach ($bad in @(@('list', 'extra'), @('install'), @('install', 'a', 'b'), @('bogus'), @('--list'))) {
    $e = Run { Invoke-Market $bad }
    CheckTrue "13c. 'market $($bad -join ' ')' is refused with the usage line" (($e -like '*Usage: takwerx market*') -and ((Out-Text) -notmatch 'STUB Install-Market')) $e
}

Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
if ($fail) { Show "::error::$fail check(s) failed"; exit 1 }
Show 'all checks passed'
