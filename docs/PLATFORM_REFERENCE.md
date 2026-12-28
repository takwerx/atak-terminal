# Platform reference: what takwerx depends on outside this repo

The outside contracts takwerx relies on. Each has an official source and a status:

- ✅ verified <date> on <box>: proven by running it; the evidence is in `docs/DECISIONS.md` (entry named).
- 🔗 link checked 2026-10-31: the URL answers (HTTP 200), nothing more.
- ❓ assumed: not proven here.

Platforms often fail vaguely on purpose. Read the spec before reasoning from the symptom.
Never put passwords, tokens or private box addresses in this file. Add a line when you learn a
contract the hard way; never delete an observation, note a disagreement next to it instead.

## Pins (`versions.env`)

Every download is checked against a SHA-256 in `versions.env` before it is unpacked or run
(DECISIONS 2026-10-19). Google publishes only SHA-1, so those SHA-256s are of files whose SHA-1
matched Google's repository XML at the time. Moving a pin means re-fetching the file, checking
it, and updating the hash together with the version.

| Dependency | Pinned | Official source | Status |
|---|---|---|---|
| Android Emulator | 37.1.11, build 15917651 | https://developer.android.com/studio/run/emulator and `dl.google.com/android/repository/emulator-<os>-<build>.zip` | 🔗 2026-10-31 (Mac zip). ✅ boots and runs ATAK, 2026-09-26 on the Studio (DECISIONS "the GPU emulator is a takwerx runtime"). The build is no longer listed in `repository2-3.xml` but the zip still downloads (DECISIONS 2026-10-19) |
| System image | Android 15, API 35, `google_apis`, r09 | `dl.google.com/android/repository/sys-img/google_apis/` | 🔗 2026-10-31 (arm64 zip). ✅ no fence leak, ATAK at 57 fps, 2026-09-27 on the Mac and the Dell (DECISIONS 2026-09-27 late night). Must be `google_apis`, not `google_apis_playstore`: the GPU runtime needs `adb root` |
| Platform-tools (Windows adb) | 37.0.1 | `dl.google.com/android/repository/platform-tools_r<ver>-win.zip` | 🔗 2026-10-31 |
| Android Emulator (Linux zip) | 37.1.11, build 15917651 (`emulator-linux_x64`) | `dl.google.com/android/repository/emulator-linux_x64-15917651.zip` | ✅ verified 2026-11-06 on an Ubuntu 24.04 cloud box: downloaded, hash matched the pin, Android 15 booted (52 s, software drawing). Like the Mac and Windows zips, not in `repository2-3.xml`, so no SHA-1 to match; the SHA-256 is of the file as downloaded |
| System image (x86-64, Linux and Windows) | Android 15, API 35, `google_apis`, r09 | `dl.google.com/android/repository/sys-img/google_apis/x86_64-35_r09.zip` | ✅ verified 2026-11-06 on the same box (booted, ATAK 5.8.0.8 installed and opened) |
| Platform-tools (Linux adb) | 37.0.1 | `dl.google.com/android/repository/platform-tools_r37.0.1-linux.zip` | ✅ verified 2026-11-06 on the same box (adb served the emulator and installed the APK); SHA-256 of a file whose SHA-1 matched Google's repository XML |
| Android SDK licence | accepted once by the user | https://developer.android.com/studio/terms | 🔗 2026-10-31 |
| MoltenVK | 1.4.2 | https://github.com/KhronosGroup/MoltenVK/releases | 🔗 2026-10-31. ✅ 1.4.2 ran a 10-minute stress clean; the emulator's bundled 1.4.0 cannot build ANGLE's pipelines (DECISIONS 2026-09-26 night) |
| Lima | 2.3.2 | https://github.com/lima-vm/lima/releases (its `SHA256SUMS` asset) | 🔗 2026-12-28 (release notes of 2.3.2 read: bug fixes, no advisory; GitHub and NVD searched; pins equal the release's `SHA256SUMS`, checked by `test_lima_pin.sh`). ✅ VM built from the template and Android 14 booted, 2026-10-19 (DECISIONS 2026-10-19) |
| Lima / scrcpy macOS floor | `limactl` and `lima-driver-krunkit` are Mach-O `minos` 26.0 in Lima 2.3.2, 2.3.0 and 2.2.0 (arm64); `limactl-menu`, `limactl-mcp` 13.0; scrcpy 5.2 and 5.0.1 `scrcpy`, `adb` 11.0 | `vtool -show-build FILE` on the unpacked, SHA-256-checked release files | ✅ verified 2026-12-28 on the Studio (the `minos` values). ❓ Whether macOS 13 to 15 runs a `limactl` marked 26.0 was not tried (no such Mac); Lima's notes state no minimum macOS and its docs say "the latest version is recommended". takwerx says "tested on macOS 26" and prints a line on older Macs (`macos_tested_note`) |
| socket_vmnet | 1.2.2 | https://github.com/lima-vm/socket_vmnet/releases | 🔗 2026-10-31. Unpacked into `/` as root, so the SHA-256 check matters most here |
| scrcpy | 5.2 | https://github.com/Genymobile/scrcpy/releases (`SHA256SUMS.txt`) | 🔗 2026-12-28 (release notes of 5.2 read: adds opt-in `--vd-desktop-mode`, takwerx uses no virtual display or `--start-app`; bundled adb 37.0.4 and SDL 3.4.22 unchanged from 5.1; 5.1 note: window size is in physical pixels, takwerx passes none; pins equal `SHA256SUMS.txt`, checked by `test_lima_pin.sh`). ✅ hardware decoding (5.0.1), about a quarter of the earlier CPU, 2026-10-20 (DECISIONS 2026-10-20 scrcpy) |
| redroid image | `14.0.0_64only-240527@sha256:0a61...` | https://hub.docker.com/r/redroid/redroid | ✅ pulled by digest in a Lima 2.2.1 VM and booted, 2026-10-19 (DECISIONS 2026-10-19). A wrong digest is refused with "manifest unknown" |
| Ubuntu guest image (redroid runtime) | whatever Lima's `_images/ubuntu-24.04` template names | https://cloud-images.ubuntu.com | ❓ not pinned by us; falls back to an undated image without a digest if the dated one cannot be fetched (DECISIONS 2026-10-19) |

## ATAK and tak.gov

- **ATAK-CIV is never fetched or shipped by takwerx.** tak.gov requires a login, so the user
  downloads the APK themselves from https://tak.gov/products/atak-civ (🔗 2026-10-31). takwerx
  finds it in Downloads or opens a file picker. APKs are never committed (CLAUDE.md).
- **Supported ATAK: 5.7 and 5.8** (README). ✅ 5.8 official release APK on the Dell, 2026-09-27;
  5.7 to 5.8 update through the Market, 2026-09-27 (DECISIONS 2026-09-27 night).
- **Release and debug ATAK builds differ.** Official release APKs have scrambled resource file
  names, so ATAK's icon comes from `resources.arsc` (`lib/apk-icon.pl`, `Takwerx.Apk` in
  `native.cs`), not from a file name. ✅ 2026-09-27 (DECISIONS 2026-09-27 night). Signing and
  ATAK version targeting facts for plugins live in the `atak-plugins` repo's CLAUDE.md.
- **Mock location does not satisfy ATAK 5.8.** takwerx feeds position as NMEA on UDP 4349
  (CLAUDE.md). ✅ recorded in CLAUDE.md; ❓ not re-proven in this pass.
- **The TAKWERX Market plugin** is ours (`takwerx/takwerx-market`). `market_install` takes the
  latest release that matches the ATAK version at run time, so it is not pinned
  (`api.github.com/repos/takwerx/takwerx-market/releases/latest`). Plugins installed through the
  Market arrive with `shouldLoad=false` until ATAK is told to load them (DECISIONS 2026-09-27 afternoon).
- **The Market catalog** (what `market list` and `market install` read) is
  `https://mapdepot.takwerx.org/depot/VERSION.CIV/product.inf`, the same file the Market plugin
  reads. One row per line, 13 comma-separated fields (a comma inside text is written `\u002c`):
  platform, type, package, label, version, revision, APK URL, icon, description, APK SHA-256,
  Android level, ATAK it is built for (`com.atakmap.app@5.8.0.CIV`), size. Only `Android,plugin`
  rows whose field 12 is exactly the installed ATAK are used. The catalog also lists third-party
  plugins hosted on their authors' own GitHub accounts, and an `app` row for ATAK itself, which this
  command never installs. ✅ read 2026-12-01 for 5.6.0, 5.7.0 and 5.8.0 (33 to 34 plugin rows each; 5.9.0 answers
  404, which is "no list for this ATAK").
- **A TAK-built plugin carries a v1 (jar) signature we can read without Java.** `META-INF/X.SF`,
  `X.EC` (or `.RSA`) and `MANIFEST.MF`, plus the v2 and v3 blocks (the `.SF` says
  `X-Android-APK-Signed: 2, 3`). `openssl smime -verify -inform DER -content X.SF -noverify`
  checks the block, `openssl pkcs7 -print_certs` gives the certificate, and the pinned SHA-256
  of it is the Market plugin's `TAK_PLUGIN_CERTS`: `33cdcb13...` (Trusted Plugin Release) and
  `f24a3805...` (Untrusted Plugin Release). ✅ 2026-12-01: all 100 plugin APKs in the 5.6.0, 5.7.0
  and 5.8.0 catalogs verify (every one carries the Untrusted Plugin Release key), with LibreSSL
  3.3.6 (macOS) and OpenSSL 4.1 (Homebrew). Names that differ only in capitals (`res/vb.xml` and
  `res/VB.xml`) occur in real plugins, so the duplicate check is case-sensitive. ❓ The Windows twin
  reads the same files with .NET's `SignedCms`; its first real-PowerShell-5.1 run is the CI job
  `market-windows` (ops #1582).
- **`adb install -r -g --pkg PACKAGE`** makes Android refuse an APK whose package is not PACKAGE, and
  refuses a replacement signed with a different key (`INSTALL_FAILED_UPDATE_INCOMPATIBLE`) or an
  older `versionCode` (`INSTALL_FAILED_VERSION_DOWNGRADE`). ✅ 2026-12-01 on the tak-official
  emulator (Android 15, ATAK 5.8.0.8): Cursorwerx 0.5 installed, loaded ("signature verified",
  "Loaded ... Cursorwerx") and updated from 0.4; a dev-signed Atmosphere on the dev emulator refused
  the TAK-signed one. A TAK-built plugin does not load on the SDK's dev ATAK
  (`NoClassDefFoundError gov/tak/api/plugin/a`), only on official ATAK.
- **GitHub's API gives 60 calls an hour per address with no token** (docs.github.com, REST API rate
  limits). Behind a shared address (office, hotspot, VPN) the answer is HTTP 403 with
  "API rate limit exceeded". The github.com pages are not under that limit, so `market_asset_url`
  falls back to them: `github.com/takwerx/takwerx-market/releases/latest` redirects to
  `.../releases/tag/TAG`, and `.../releases/expanded_assets/TAG` lists the APK links.
  ✅ verified 2026-11-25 on the Mac Studio with its API quota at 0: API 403, the redirect and the
  asset list answered, and the 5.8.0 and 5.7.0 APK links came back (ops #1274). The expanded_assets
  page is a GitHub web page, not a documented API: if GitHub changes it, the fallback finds nothing
  and `test_market_lookup.sh` would still pass, so re-check it by hand when the Market step says
  "No Market build" while the release page shows one.

## Android Emulator behaviour we depend on

Each is Google's code, observed in the pinned build. Re-check all of them when the emulator pin
moves.

- **Disk:** at first-time setup the emulator wants 1.2 times `disk.dataPartition.size` free in the
  device folder (12288 MB for our 10G), only while `userdata-qemu.img` does not exist.
  ✅ 2026-10-09 (DECISIONS 2026-10-09). takwerx checks first (`emu_data_disk_check`,
  `Test-AvdDiskSpace`).
- **Graphics on Windows:** Google forces SwiftShader (CPU drawing) for old GPUs by PCI id, from
  `emulator/lib/emu-original-feature-flags.protobuf` in the pinned build; no driver update lifts
  it. ✅ 2026-09-29 (DECISIONS 2026-09-29 first Windows PC). takwerx keeps a copy of the list in
  `lib/windows/emulator.ps1` to refresh when the pin moves.
- **NVIDIA driver floor on Windows:** the emulator's `hasSufficientHwGpu` check exits at once
  with `GPU driver is not supported to run avd ... Minimum driver version required: 553.35.0` for
  an NVIDIA driver older than that (seen: NVS 510, 475.14, Vulkan 1.2.175). Windows shows the
  driver as `30.0.14.7514`; NVIDIA's number is its last five digits (`475.14`). ✅ the refusal
  text, 2026-11-09 from a user's `emulator.log` (atak-terminal #19). ❓ Not verified on a real
  PC: that `ANDROID_EMU_VK_SELECT_GPU=Intel` makes the check judge the Intel chip instead.
- **No graphics chip at all on Windows (a cloud PC or virtual machine):** the emulator cannot create
  a Vulkan instance (`VK_ERROR_INCOMPATIBLE_DRIVER`), logs `FATAL | Could not detect GPU for Vulkan
  compatibility checks. Please try updating your GPU Drivers.` to its standard output
  (`emulator.log`, not the `.err` file) and exits; Android never boots. ✅ verified 2026-11-27 on a
  Windows 11 Pro 24H2 Azure VM (Standard_D4s_v6, only `Microsoft Hyper-V Video`, WHPX on), emulator
  37.1.11 (ops #1436). takwerx reads that line (`Get-GpuMissing`) to say so in its error.
  With `-gpu swiftshader_indirect` the same box does not boot reliably: `netsimd.exe` crashes at start
  and qemu exits within about 90 s in 4 of 5 tries (ops #1376); in one try qemu ran 16 minutes with
  adb never answering, the hang `Invoke-Limited` now bounds.
- **Hypervisor:** `emulator -accel-check`; on Windows 11 with virtualization-based security,
  Windows' own hypervisor is enough, no WHPX switch needed. ✅ 2026-09-27 on the Dell (DECISIONS 2026-09-27 afternoon).
- **Image upgrade keeps data** only if `version_num.cache` is written with the new build number
  before the first start; otherwise the emulator silently recreates the data overlay.
  ✅ 2026-09-27 (DECISIONS 2026-09-27 late night; `emu_upgrade_image`, `Update-AvdImage`).
- **GPU path:** MoltenVK, with ANGLE's `warmUpPipelineCacheAtLink` feature disabled by
  `setprop debug.angle.feature_overrides_disabled` from a root shell after boot; the emulator's
  own `-feature`/`-prop` routes do not reach ANGLE. ✅ 2026-09-26 (DECISIONS 2026-09-26 night).
- **Android 14 guest graphics leaks one fence file descriptor per frame**; Android 15 does not.
  Do not go back to 14 on the emulator runtime. ✅ 2026-09-27 (DECISIONS 2026-09-27 late night).
- **Code signing:** re-signing Google's emulator binary strips the hypervisor entitlement and
  the emulator will not start; the patched copy is signed ad hoc with the entitlements it had
  (DECISIONS 2026-09-26 "how it installs" and "the GPU emulator is a takwerx runtime"). ✅ on the Studio and the MacBook.
- **Qt's compiled-in `qt.conf` and the window title format string** are patched in our private
  copy; the revision tag in `emu_prepare` must change whenever the patch does (CLAUDE.md,
  DECISIONS 2026-09-27).
- **DNS (`-dns-server`):** by default the emulator hands Android the PC's own DNS servers. On one
  Windows 11 PC (0.2.15, atak-terminal #44) Android could not look up any name (Chrome included) until
  `-dns-server 1.1.1.1,8.8.8.8` was added. That fix is the reporter's word; we have not seen the
  failure. On the Mac emulator (tak-dev, 2026-11-28) the option is accepted and appears on the process
  line, but a run with only a dead server (`192.0.2.1`) still resolved names, so the Mac emulator seems
  to fall back to the host's DNS: failover between the listed servers is NOT proven, and the Windows
  failure cannot be reproduced on a Mac. takwerx uses the option only where it measured the failure
  (DECISIONS 2026-11-28).

## Host platforms

- **macOS:** Apple Silicon and macOS 13 or newer for the emulator runtime; Intel Macs use the
  slower redroid runtime and are untested. macOS Local Network privacy will eventually break adb
  to Android's LAN address, so adb always goes to `127.0.0.1:5555` through takwerx's own adb
  server on port 5038 (CLAUDE.md). ✅ recorded in CLAUDE.md.
- **Linux:** Intel or AMD only; Google ships no Linux emulator for Arm (the only Linux emulator
  zip in Google's repository is `emulator-linux_x64`; ❓ not re-checked against
  `repository2-3.xml` because the pinned build is no longer listed). Needs `/dev/kvm` usable
  by the user (the `kvm` group). ✅ 2026-11-06: refusal on Arm and the KVM message are covered by
  `.github/ci/test_linux_host.sh`; a real boot happened on an x86-64 Ubuntu 24.04 cloud VM with
  nested KVM. The emulator needs system libraries a server image lacks (`libX11-xcb`,
  `libpulse`, `libxkbfile`, `libXi`) ✅ 2026-11-06 (DECISIONS 2026-11-06). Without a window the
  process is `qemu-system-x86_64-headless` ✅ 2026-11-06. ❓ Not verified: a real GPU (host
  Vulkan under guest ANGLE), a real desktop window and its launcher entry in a desktop menu,
  GeoClue position, Wayland.
- **Windows:** PowerShell 5.1 syntax, ASCII only (it reads a BOM-less file as the ANSI code page).
  Minimum 8 GB and 4 threads, warns below 16 GB (DECISIONS 2026-09-29). ✅ on the Dell.
- **Lima VM (redroid runtime):** provisioning runs only on a fresh VM (`/etc/takwerx-provisioned`);
  the VM's own kernel upgrade once lost binder (DECISIONS 2026-09-22 later). ✅ on the Studio.
  Validate the rendered instance file, not the template (`@CPUS@` placeholders make the
  template fail `limactl validate`).

## Update and state safety (audit of 0.2.15, ops #1319)

What an update meets on a machine that already has Android, and what takwerx does. "Tested" means
the real takwerx functions ran with the VM, the network or the machine's tools replaced by logging
stubs (`.github/ci/test_android_image.sh`, `test_update_safety.sh`, `test_market_lookup.sh`), on the
Studio (macOS, Apple Silicon, bash 3.2) and in an Ubuntu 24.04 container (bash 5). No real Lima VM,
Windows PC or Intel Mac ran these paths.

- **Which image wrote the data (redroid).** The `takwerx-data` volume outlasts the container. Every
  container now carries the label `takwerx_image=<REDROID_IMAGE pin>`; a container made from another
  pin is replaced on the next start and the volume stays; config `DATA_IMAGE` names the pin that last
  made a container; a pin older than `DATA_IMAGE` (by the date in the tag, `...-240527`) is refused with
  the way out (`takwerx update`, or `takwerx reset`). A floating tag (`-latest`) has no date and is never
  judged older. A `DATA_IMAGE` for a volume that is gone is dropped. ✅ tested 2026-11-26. Docker prints
  `<no value>` for a missing label with `{{.Config.Labels.takwerx_image}}` and the value for a set one
  ✅ 2026-11-26 on the Studio's Docker; podman uses the same Go template ❓ not run on a real podman, so
  `container_image` treats an empty answer and `<no value>` alike and falls back to `{{.ImageName}}`.
  Today the old and new pin are the same image, so no install changes.
- **Tools are never replaced under a running Android.** `takwerx init` and `takwerx update` stop a
  running Android (a clean stop, ATAK saves) before they replace the emulator, the system image,
  MoltenVK, scrcpy, Lima or the Linux and Windows platform tools, and start it again after. When Lima
  changes the VM stops too. A tool NEWER than its pin is kept (ops #1318, `tool_needs`), so it does not
  stop Android either: the stale checks use the same rule as the installs. ✅ order and the newer-tool
  case tested 2026-11-26 (Mac and Linux code); the Windows twin
  (`Test-EmuToolsStale`, `Invoke-Init`) ❓ is only parsed in CI, not run on a PC.
- **The Market plugin is verified.** GitHub gives every release asset a SHA-256 (`digest` in the API,
  `sha256:` on the `expanded_assets` page, ✅ read 2026-11-26 for takwerx-market v1.8). The download
  refuses and deletes a file that does not match it, and a file listed with no SHA-256 is not
  installed. This proves the file is the one GitHub lists, not who published it. It is still
  installed with `-g`. An older APK over a newer one fails with a warning (safe) ❓ read from code, not run.
- **Cache.** A failed unzip removes its `cache/unpack.*` folder (1 to 4 GB); every emulator step first
  removes leftover `unpack.*` and `*.part`, and zips and tarballs of tools that are no longer pinned.
  ✅ tested 2026-11-26.
- **Intel Mac.** The emulator build is Apple Silicon's. `takwerx init --runtime emulator` and
  `takwerx runtime emulator` refuse on an Intel Mac, and a saved `RUNTIME=emulator` that came over with
  Migration Assistant reads as redroid. ✅ tested 2026-11-26 with a stubbed `uname`; no Intel Mac ran it.
- **Read from code, not changed or run on a host:** downloads go to `*.part` and move into place only
  after the SHA-256 matches (`download`, `Get-Download`; the refusal and the deleted file ✅ tested);
  `config_set` writes a temp file and renames it; `update_check` never reports a version older than
  the installed one (it compares with `sort -V`); a VM provisioned by an older takwerx keeps its
  provisioning (it runs once, `/etc/takwerx-provisioned`; the template has not changed since 0.1.0).
- **Still needs a real host** (not tested): Lima 2.2.x to 2.3.0 on an Intel Mac in bridged mode,
  where `bridged_ready` only tests that the socket_vmnet and sudoers files exist; the VM base
  `ubuntu-24.04` and the unpinned `apt-get install` in the provisioning script (safe today because it
  runs once); a 0.1.x VM updated to 0.2.15 and later.

## How users receive takwerx

- **Users receive tags, never the head of `main`.** `install.sh` and `takwerx update` read
  `VERSION` on `main` and fetch the tarball of tag `v<VERSION>`
  (`github.com/takwerx/atak-terminal/archive/refs/tags/v<VERSION>.tar.gz`); the daily notice fires
  when `VERSION` moves. So `VERSION` on `main` must always be a published tag, and the newest
  `CHANGELOG.md` section must be that version. ✅ 2026-09-27 (DECISIONS 2026-09-27 later);
  checked on every PR by `.github/ci/release_hygiene.sh`.
- On `dev` the version may carry a `-dev` suffix and be ahead of the newest tag.
- Release notes are written for the testers, in plain words (CLAUDE.md).
- **Nothing here moves a customer backwards (ops #1318, same trap as the Authentik redis crash loop,
  ops #1306).** What is installed is never replaced by something older:
  - The install line and `takwerx update` refuse a takwerx lower than the installed `VERSION` or
    than the highest one that ran here (`$TAKWERX_ROOT/state/highest`, line `takwerx=X.Y.Z`),
    unless `TAKWERX_ALLOW_DOWNGRADE=1`. The version `VERSION` on `main` names must be exactly
    `X.Y.Z`, and the tag's own `VERSION` file must say the same, before the old copy is replaced.
    `release.sh` refuses a version lower than the newest tag.
  - A tool (Lima, scrcpy, emulator, system image revision, MoltenVK, adb) newer than its pin stays;
    only a missing, unreadable or older one is installed (`tool_needs`).
  - An Android device on a newer image (`android-36`) or another flavor of the pinned Android is left
    as it is; a device is moved only from an OLDER image, and only with a whole copy of its data
    (made under `.partial`, renamed when whole) and the image's build number. A device whose data
    has run on a newer Android (`android_api=` in the same state file) is not moved down.
    The copy goes only once Android booted and ATAK is there (where takwerx installed it).
  - Assumed, never run: that Android 15 can boot data an Android 16 wrote. That is why it is refused.
  - **Cannot be fixed for already-installed clients:** `takwerx update` runs the INSTALLED copy's
    code before the swap, so releases before this guard (0.2.15 and older) still go to whatever
    `VERSION` on `main` names. The guard protects from the release that ships it onward.
    Clients of 0.1.x and 0.2.0 fetch `heads/main` of `takwerx-desktop` through the repository
    rename redirect; `tools/release-smoke.sh` runs the update from the newest release, v0.2.0 and the
    oldest release.
