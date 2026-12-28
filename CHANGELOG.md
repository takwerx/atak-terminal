# Changelog

Newest first. `takwerx update` brings an installed Mac to the newest release; the app
icon mentions a new release within a day of it, and so do `takwerx up` and
`takwerx status` in a terminal.

## 0.2.19 — 2026-12-28

- **Newer helper tools on the Mac.** takwerx now installs Lima 2.3.2 and scrcpy 5.2 on a Mac
  (before: Lima 2.3.0 and scrcpy 5.0.1). Lima runs the Android machine. scrcpy shows the
  Android screen and takes your mouse and keyboard. takwerx checks both downloads before it
  uses them. The commands you type do not change.
- **On a Mac, the update restarts Android once.** The update replaces the helper tools, so
  takwerx stops Android first and starts it again after. ATAK closes and opens again.
  Your ATAK settings and data stay. This is true for both Mac runtimes (the Google emulator,
  the default on Apple silicon, and the Android machine in a Lima VM).
- **Windows and Linux: no change.** This release changes nothing there. `takwerx update`
  installs 0.2.19 and keeps what you have.
- **Intel Macs stay an untested beta.** The new Lima and scrcpy files for Intel download, pass
  the check and start. No person has run a full install on an Intel Mac yet.
- **Tested on macOS 26 only.** The Lima and scrcpy files were tried on macOS 26 on Apple
  silicon. macOS 13 to 15 is untested, because the Lima tool is built for macOS 26. On those
  Macs takwerx prints one line that says so and goes on. It does not stop.
- **Going back to 0.2.18.** If you go back on purpose, the older takwerx runs with the newer
  helper tools. They keep working.

**How to get it**

- **Already installed:** open Terminal on a Mac or Linux, or PowerShell on Windows, and run
  `takwerx update`. On a Mac, Android and ATAK restart once. On Windows and Linux they keep
  running.
- **New install on a Mac or Linux** (Terminal):
  `curl -fsSL https://raw.githubusercontent.com/takwerx/atak-terminal/main/install.sh | bash`
- **New install on Windows** (PowerShell):
  `irm https://raw.githubusercontent.com/takwerx/atak-terminal/main/install.ps1 | iex`

## 0.2.18 — 2026-12-03

- **Install Market plugins from the terminal.** `takwerx market list` shows the Market's plugins
  for your ATAK and which ones are installed. `takwerx market install NAME` installs one (use the
  name shown in the list, capitals and spaces do not matter), or updates it if the Market has a
  newer version. Before anything is installed, takwerx checks that the plugin is signed by the TAK
  Product Center and is the file the Market lists; if not, it refuses and installs nothing. If
  Android is out of space, it says so in plain words and changes nothing. It works on Mac, Linux
  and Windows. ATAK must have been started once and its first questions answered. Plain
  `takwerx market` works as before (it installs the TAKWERX Market plugin). Any other word after
  `takwerx market` is now an error.

**How to get it**

- **Already installed:** open Terminal on a Mac or Linux, or PowerShell on Windows, and run
  `takwerx update`. Android and ATAK keep running.
- **New install on a Mac or Linux** (Terminal):
  `curl -fsSL https://raw.githubusercontent.com/takwerx/atak-terminal/main/install.sh | bash`
- **New install on Windows** (PowerShell):
  `irm https://raw.githubusercontent.com/takwerx/atak-terminal/main/install.ps1 | iex`

## 0.2.17 — 2026-12-01

- **A Mac keeps Android running when you close the Terminal window.** Closing the window that
  started Android used to power Android off. Now Android runs on its own. This starts with the
  next time Android starts, so after the update run `takwerx restart` once, or let a restart or
  reboot do it.
- **takwerx no longer waits for ever on a frozen Android.** `takwerx update`, `restart` and
  `down` now give up on a frozen emulator and stop it. This takes about three minutes on a Mac,
  Linux and Windows (before, it never ended). A later start works and your data is kept.
- **Windows: "Waiting for Android" can no longer hang.** Each check has a time limit. A PC with no
  graphics chip it can use (a cloud PC, for example) now gets a plain message that says so.
- **Windows: Android gets public DNS only on a PC that needs it.** On a PC where Android can reach
  the internet by number but cannot look up a name, takwerx now sets public DNS (1.1.1.1 and
  8.8.8.8) once and restarts Android. Other PCs are not changed, and Mac and Linux are not changed.

**How to get it**

- **Already installed:** open Terminal on a Mac, or PowerShell on Windows, and run
  `takwerx update`. On a Mac, then run `takwerx restart` once (about a minute); ATAK comes
  back with its data.
- **New install on a Mac or Linux** (Terminal):
  `curl -fsSL https://raw.githubusercontent.com/takwerx/atak-terminal/main/install.sh | bash`
- **New install on Windows** (PowerShell):
  `irm https://raw.githubusercontent.com/takwerx/atak-terminal/main/install.ps1 | iex`

## 0.2.16 — 2026-11-30

- **takwerx never moves you back to an older version.** `takwerx update` and the install line
  now refuse a version that is older than the one you already have, and they refuse an answer
  from GitHub that is not a version number (a hotel or airport sign-in page, for example).
  When they refuse, nothing changes. To go back on purpose:
  `TAKWERX_ALLOW_DOWNGRADE=1 takwerx update`. From this release takwerx refuses to go back to
  an older version. Copies of 0.2.15 and older still update to whatever the newest release is.
- **An update keeps newer tools and a newer Android.** A newer emulator, Lima or adb that you
  put in place stays. An Android device on a newer image is left alone, or takwerx stops with a
  clear message and changes nothing.
- **Android is no longer stopped under a running update, and old Android images are replaced.**
  When an update has to replace the emulator, Lima or adb, takwerx first stops Android cleanly
  and starts it again afterwards. On a Mac that runs Android in the VM, an Android made from an
  older image is replaced once; your data stays. An update cut off half way leaves no big
  temporary folders behind.
- **The Market plugin step works when GitHub limits your address, and the plugin file is
  checked.** If GitHub's API says "rate limit", takwerx reads the release page instead. The
  plugin is installed only if it matches the checksum GitHub lists for it.
- **An Intel Mac is no longer given the Apple-silicon emulator.**
- **Updating from an older takwerx works on every computer.** The new version record is
  made on first run, so an update from 0.2.15 or older (which have no record yet) finishes,
  restarts Android if needed and opens ATAK as before.
- **An update never asks for the ATAK file in the middle of the update.** If Android was slow
  to switch off and takwerx had to stop it, the update now waits until it has really stopped
  before it goes on (Mac). Before, a file picker could open and hold the update.
- **On Linux, closing the terminal no longer shuts Android down.** Android now runs on its
  own, so the terminal you started it from can close.
- **A new install no longer prints a "No such file or directory" line** before it goes on.

**How to get it**

- **Already installed:** open Terminal on a Mac, or PowerShell on Windows, and run
  `takwerx update`. If Android is running, it restarts by itself (about a minute) and ATAK
  comes back with its data.
- **New install on a Mac or Linux** (Terminal):
  `curl -fsSL https://raw.githubusercontent.com/takwerx/atak-terminal/main/install.sh | bash`
- **New install on Windows** (PowerShell):
  `irm https://raw.githubusercontent.com/takwerx/atak-terminal/main/install.ps1 | iex`

## 0.2.15 — 2026-11-25

- **A new install no longer stops at Android's home screen.** When the ATAK APK was in
  Downloads, `takwerx init` asked "Install it?" in Terminal, but only after the Android
  window had opened on top of Terminal. You saw Android with Chrome and no ATAK, while
  takwerx waited for an answer you could not see. A new install now asks before Android
  starts, then opens Android and goes straight on to ATAK. The same fix is in the
  Windows version.
- **`takwerx uninstall` cleans up completely** (Mac and Linux). It now also removes the
  line it added to your shell profile (`~/.zshrc`), and it no longer ends with a
  "No such file or directory" error.

**How to get it**

- **Already installed:** open Terminal on a Mac, or PowerShell on Windows, and run
  `takwerx update`. If Android is running, it restarts by itself (about a minute) and
  ATAK comes back with its data.
- **New install on a Mac or Linux** (Terminal):
  `curl -fsSL https://raw.githubusercontent.com/takwerx/atak-terminal/main/install.sh | bash`
- **New install on Windows** (PowerShell):
  `irm https://raw.githubusercontent.com/takwerx/atak-terminal/main/install.ps1 | iex`

## 0.2.14 — 2026-11-17

- **Command+V pastes Mac text into Android** (Mac). Copy a text on the Mac, click into a
  field in ATAK or Chrome, and press Command+V: the text is typed in, within about a second
  for a long enrollment link. Before, the Mac clipboard reached Android once and then often
  not again, and in ATAK paste often did nothing. Text only; very unusual characters
  (emoji, accented letters) may not come through. A copied text that ends in a new line
  does not press Enter by itself.
- **Mac, redroid runtime: `takwerx init --runtime redroid` no longer stops with "Android did not
  come up".** On an Apple-silicon Mac, `init` looked for the emulator's Android while the new
  VM's Android was already running, waited five minutes and gave up a moment before the next
  command found Android at once. It now looks in the right place from the start, so a fresh
  install carries on to ATAK without you running `takwerx apk` by hand.

**How to get it**

- **Already installed:** open Terminal on a Mac, or PowerShell on Windows, and run
  `takwerx update`. If Android is running, it restarts by itself (about a minute) and
  ATAK comes back with its data.
- **New install on a Mac or Linux** (Terminal):
  `curl -fsSL https://raw.githubusercontent.com/takwerx/atak-terminal/main/install.sh | bash`
- **New install on Windows** (PowerShell):
  `irm https://raw.githubusercontent.com/takwerx/atak-terminal/main/install.ps1 | iex`

## 0.2.13 — 2026-11-17

- **Enroll ATAK from a TAK Portal QR code by dragging it onto the window** (Mac). ATAK
  Terminal has no camera, so ATAK cannot scan a QR code. Save the QR code as a picture,
  drag it onto the ATAK screen, and ATAK starts enrollment within a few seconds, the same
  as after a scan on a phone. Pictures without a TAK enrollment code are left alone.
- **`takwerx enroll`** does the same from Terminal: give it the `tak://` link from the
  portal or the QR picture. Chrome inside ATAK Terminal does not open a `tak://` link
  that you type or paste in its address bar; this is the way around that.

**How to get it**

- **Already installed:** open Terminal on a Mac, or PowerShell on Windows, and run
  `takwerx update`. If Android is running, it restarts by itself (about a minute) and
  ATAK comes back with its data.
- **New install on a Mac or Linux** (Terminal):
  `curl -fsSL https://raw.githubusercontent.com/takwerx/atak-terminal/main/install.sh | bash`
- **New install on Windows** (PowerShell):
  `irm https://raw.githubusercontent.com/takwerx/atak-terminal/main/install.ps1 | iex`

## 0.2.12 — 2026-11-17

- **Updates the VM tool Lima to 2.3.0, which fixes two security issues.** Mac installs that
  use the VM runtime fetch it on their next start. Your saved settings and your VM stay as they are.
- **Windows: a PC with an old NVIDIA card and Intel graphics now starts.** Google's emulator
  quits at once if the NVIDIA driver is older than 553.35 (cards such as the NVS 510 stop at
  475 and cannot be updated). takwerx now draws Android on the Intel (or AMD) graphics in that
  case. If the emulator still refuses the driver, takwerx says so and what to do, instead of
  "Android did not come up". Not yet seen on a real PC: reported from one, fixed from its log.
- **Linux (first version, for Intel and AMD computers).** The same one-line install as the
  Mac. It runs Google's Android Emulator on your computer's own virtualization (KVM), checks
  every download before using it, and adds a **TAKwerx ATAK Terminal** entry to your
  applications menu. On a minimal install it tells you which system libraries to add.
- **What we have seen working:** on a plain Ubuntu 24.04 cloud machine, Android 15 started,
  ATAK 5.8 installed and opened to its first screen. **What we have not seen yet:** speed on a
  real graphics card, and the window on a real desktop. Without a graphics device, Android is
  drawn by the processor and is slow.
- **Not supported:** Linux on Arm computers. Google makes no Android emulator for them, and
  takwerx says so instead of failing halfway.
- Position on Linux: type coordinates, use the IP address, or turn it off. "Here" works only on
  desktops that have a location service.

**How to get it**

- **Already installed:** open Terminal on a Mac, or PowerShell on Windows, and run
  `takwerx update`. If Android is running, it restarts by itself (about a minute) and
  ATAK comes back with its data.
- **New install on a Mac or Linux** (Terminal):
  `curl -fsSL https://raw.githubusercontent.com/takwerx/atak-terminal/main/install.sh | bash`
- **New install on Windows** (PowerShell):
  `irm https://raw.githubusercontent.com/takwerx/atak-terminal/main/install.ps1 | iex`

## 0.2.11 — 2026-10-25

- **takwerx leaves your USB phones alone.** takwerx runs its own adb, and it used to look
  for USB phones too, so it fought with Android Studio or your own `adb` over a phone
  plugged into the Mac or PC. It now only talks to takwerx's own Android.
- **A restart in bridged mode no longer loses Android for five minutes** (redroid
  runtime). takwerx's adb no longer scans for emulators on the Mac either, which is what
  made it lose track of Android after a restart; it also stops it from claiming other
  emulators you run on the Mac.
- **`takwerx update` fixes this right away.** The old adb keeps running after an update,
  so `takwerx update` (and a restart) now replace it once by itself. No reboot needed;
  ATAK and its data stay as they are.

**How to get it**

- **Already installed:** open Terminal on a Mac, or PowerShell on Windows, and run
  `takwerx update`. If Android is running, it restarts by itself (about a minute) and
  ATAK comes back with its data.
- **New install on a Mac** (Terminal):
  `curl -fsSL https://raw.githubusercontent.com/takwerx/atak-terminal/main/install.sh | bash`
- **New install on Windows** (PowerShell):
  `irm https://raw.githubusercontent.com/takwerx/atak-terminal/main/install.ps1 | iex`

## 0.2.10 — 2026-10-22

- **ATAK no longer says it "exited uncleanly" after a restart** (redroid runtime). takwerx
  ended ATAK abruptly, so a restart, `takwerx down` or a network switch soon after ATAK
  opened left ATAK asking "Load Plugins?" at every start. takwerx now closes ATAK the way
  swiping it out of Recents does, so ATAK shuts down cleanly and opens straight to the
  map. A question already stuck from an older version goes away after the first restart.
  ATAK's EULA, dismissed hints, file access and files are kept.

**How to get it**

- **Already installed:** open Terminal on a Mac, or PowerShell on Windows, and run
  `takwerx update`. If Android is running, it restarts by itself (about a minute) and
  ATAK comes back with its data.
- **New install on a Mac** (Terminal):
  `curl -fsSL https://raw.githubusercontent.com/takwerx/atak-terminal/main/install.sh | bash`
- **New install on Windows** (PowerShell):
  `irm https://raw.githubusercontent.com/takwerx/atak-terminal/main/install.ps1 | iex`

## 0.2.9 — 2026-10-21

- **Every download is checked before it is used.** Each file takwerx downloads (Lima,
  scrcpy, the emulator, Android, MoltenVK, socket_vmnet, platform-tools) now has to match
  a SHA-256 fingerprint pinned in takwerx, and the redroid image is pulled by its digest.
  A file that doesn't match is deleted and takwerx stops with a clear message, before
  anything is unpacked or run. Lima goes from 2.2.0 to 2.2.1 (upstream hardening).
- **The redroid window uses the Mac's video hardware.** scrcpy goes from 4.1 to 5.0.1,
  which decodes the picture with the GPU: about a quarter of the CPU it used before. Its
  adb is 37.0.1, the same as on Windows.
- **ATAK no longer asks for file access after a restart** (redroid runtime). Android saved
  the "All files access" grant only after a delay, and stopping Android lost it; takwerx
  now saves it at once and grants it again at every start.

On `takwerx update`, Lima 2.2.1 is downloaded (about 37 MB). Your VM, Android and ATAK's
data stay as they are.

**How to get it**

- **Already installed:** open Terminal on a Mac, or PowerShell on Windows, and run
  `takwerx update`. If Android is running, it restarts by itself (about a minute) and
  ATAK comes back with its data.
- **New install on a Mac** (Terminal):
  `curl -fsSL https://raw.githubusercontent.com/takwerx/atak-terminal/main/install.sh | bash`
- **New install on Windows** (PowerShell):
  `irm https://raw.githubusercontent.com/takwerx/atak-terminal/main/install.ps1 | iex`

## 0.2.8 — 2026-10-09

- **Too little free disk space is now said plainly.** Google's emulator wants 12 GB free
  before it creates Android's data the first time, and with less it quit, leaving only
  "Android did not come up". takwerx now checks for that before it downloads anything and
  again before Android's first start, and says how much space is free, how much is
  needed, and where. A new install needs about 23 GB free.

**How to get it**

- **Already installed:** open Terminal on a Mac, or PowerShell on Windows, and run
  `takwerx update`. If Android is running, it restarts by itself (about a minute) and
  ATAK comes back with its data.
- **New install on a Mac** (Terminal):
  `curl -fsSL https://raw.githubusercontent.com/takwerx/atak-terminal/main/install.sh | bash`
- **New install on Windows** (PowerShell):
  `irm https://raw.githubusercontent.com/takwerx/atak-terminal/main/install.ps1 | iex`

## 0.2.7 — 2026-10-09

- **Mac: full screen on an external monitor is centred.** On a monitor shaped
  differently from your Mac's screen, ATAK keeps its proportions in full screen, and the
  spare width showed as one black strip on the right. The map now sits in the middle,
  with an even strip on each side. On the Mac's own screen nothing changes.

**How to get it**

- **Already installed:** open Terminal on a Mac, or PowerShell on Windows, and run
  `takwerx update`. If Android is running, it restarts by itself (about a minute) and
  ATAK comes back with its data.
- **New install on a Mac** (Terminal):
  `curl -fsSL https://raw.githubusercontent.com/takwerx/atak-terminal/main/install.sh | bash`
- **New install on Windows** (PowerShell):
  `irm https://raw.githubusercontent.com/takwerx/atak-terminal/main/install.ps1 | iex`

## 0.2.6 — 2026-10-09

- **Mac: the window has its title-bar buttons again.** The red, yellow and green buttons
  at the top left of the ATAK window are always there now, including after you move the
  window to another display. The green one takes ATAK full screen.

**How to get it**

- **Already installed:** open Terminal on a Mac, or PowerShell on Windows, and run
  `takwerx update`. If Android is running, it restarts by itself (about a minute) and
  ATAK comes back with its data.
- **New install on a Mac** (Terminal):
  `curl -fsSL https://raw.githubusercontent.com/takwerx/atak-terminal/main/install.sh | bash`
- **New install on Windows** (PowerShell):
  `irm https://raw.githubusercontent.com/takwerx/atak-terminal/main/install.ps1 | iex`

## 0.2.5 — 2026-09-30

- **Chrome no longer gets stuck on its welcome screen.** Opened for the first time,
  Chrome showed "Welcome to Chrome" and never let you continue, because that screen
  waits for Google Play services, which takwerx switches off. Chrome now skips it and
  opens straight to a tab, so TAK Portal links and anything else you open in Chrome work
  from the first time. If Chrome is stuck on that screen for you now, the update fixes
  it: after the restart, open Chrome again.

**How to get it**

- **Already installed:** open Terminal on a Mac, or PowerShell on Windows, and run
  `takwerx update`. If Android is running, it restarts by itself (about a minute) and
  ATAK comes back with its data.
- **New install on a Mac** (Terminal):
  `curl -fsSL https://raw.githubusercontent.com/takwerx/atak-terminal/main/install.sh | bash`
- **New install on Windows** (PowerShell):
  `irm https://raw.githubusercontent.com/takwerx/atak-terminal/main/install.ps1 | iex`

## 0.2.4 — 2026-09-29

- **ATAK opens once.** At every start, takwerx sent ATAK to Android's home screen and
  back again, so it looked as if ATAK opened, closed and opened again. That worked around
  text fields not taking typing after a start on Android 14. Android 15, which everyone
  has had since 0.2.1, does not need it, so ATAK now simply opens. If a text field ever
  ignores your typing right after a start, tell us.
- When ATAK stops responding and takwerx restarts it, it no longer does the same
  home-and-back either.

**How to get it**

- **Already installed:** open Terminal on a Mac, or PowerShell on Windows, and run
  `takwerx update`. If Android is running, it restarts by itself (about a minute) and
  ATAK comes back with its data.
- **New install on a Mac** (Terminal):
  `curl -fsSL https://raw.githubusercontent.com/takwerx/atak-terminal/main/install.sh | bash`
- **New install on Windows** (PowerShell):
  `irm https://raw.githubusercontent.com/takwerx/atak-terminal/main/install.ps1 | iex`

## 0.2.3 — 2026-09-29

- **Full screen.** `takwerx fullscreen on` gives ATAK the whole screen. Android restarts
  once to take the new size, and from then on ATAK opens full screen.
  - **Windows:** no title bar, side toolbar or taskbar. **F11** switches between full
    screen and a normal window. On laptops where F11 is a media key, **Ctrl+Alt+F** does
    the same.
  - **Mac:** the usual macOS full screen, with the menu bar and Dock hidden and the map
    below the notch. **Ctrl+Cmd+F** or the green button switches. The green button now
    works even with full screen off.
  - `takwerx fullscreen off` goes back to a normal window.
- **ATAK is no longer restarted over and over when a plugin makes it pause at start.**
  When Android reported ATAK as not responding, takwerx restarted it straight away. A
  plugin that holds ATAK up for a few seconds while it loads then did the same after
  every restart, so ATAK restarted every two minutes. takwerx now waits up to 30 seconds
  and leaves ATAK alone if it recovers by itself. (Seen with an older build of the
  Atmosphere plugin.)
- **Windows:** `takwerx anr` shows why ATAK last stopped responding. If ATAK freezes on
  you, send us what it prints.

**How to get it**

- **Already installed:** open Terminal on a Mac, or PowerShell on Windows, and run
  `takwerx update`. If Android is running, it restarts by itself (about a minute) and
  ATAK comes back with its data. If you skipped 0.2.1, this update also downloads
  Android 15 once (about 1.8 GB), so give it a few minutes.
- **Then, to try full screen:** `takwerx fullscreen on`
- **New install on a Mac** (Terminal):
  `curl -fsSL https://raw.githubusercontent.com/takwerx/atak-terminal/main/install.sh | bash`
- **New install on Windows** (PowerShell):
  `irm https://raw.githubusercontent.com/takwerx/atak-terminal/main/install.ps1 | iex`

## 0.2.2 — 2026-09-29

- **The installer checks the computer first.** Before downloading anything it checks the
  free disk space and, on Windows, the memory, the processor and the graphics chip. If
  one falls short, it says which and stops, instead of leaving you with a blank window.
  The minimums are in the README under "What you need".
- Windows: Google's Android Emulator refuses some older graphics chips, such as the
  Intel HD Graphics 520 and 620 in many 2015 to 2017 laptops, and draws Android on the
  processor instead, which is far too slow for ATAK. takwerx now says so at install,
  and stops the emulator with the same message if it happens anyway.
- Windows: when Windows Hypervisor Platform is off, the installer now says so after
  0.44 GB of downloads instead of 2.2 GB.
- Windows: pinning the window to the taskbar while Android was still starting could
  leave a pin that shows "libandroid-emu-agents.dll was not found". The window now
  takes TAKwerx ATAK Terminal's name within seconds of appearing. If you have such a pin,
  unpin it and pin the window again.
- Windows: opening the icon while ATAK was already running added one more copy of a
  background helper each time, and each copy restarted ATAK when it stopped responding.
  Now there is only ever one.

On a Mac or Windows: `takwerx update`. On Windows it restarts Android by itself (about a
minute); ATAK and its data come back.

## 0.2.1 — 2026-09-27

- **ATAK no longer freezes after 10 to 30 minutes.** Android 14's graphics in the emulator
  leaked one file handle per frame the map draws. ATAK reaches Android's limit of 32,768
  in about ten minutes, its network connections start failing well before that, and then
  it stops responding. takwerx now runs Android 15, which does not leak. Your device moves
  to Android 15 by itself at the next start after `takwerx update`, with ATAK, plugins,
  servers, certificates and maps kept. It downloads Android 15 once (about 1.7 GB), and
  that first start takes a little longer.
- `takwerx update` finishes by itself: if Android is running on what the update
  replaced, it is restarted onto the new version (a clean power-off, about a minute) and
  ATAK reopens with its data. No `takwerx restart` afterwards.
- ATAK's permissions are re-applied at every start, so ATAK does not ask for file access
  again after a restart.
- Windows: when Windows Hypervisor Platform is off, the installer explains step by step
  how to switch it on.

On a Mac or Windows: `takwerx update`. That is all; it restarts Android by itself.

## 0.2.0 — 2026-09-27

- **Windows.** One line in PowerShell installs TAKwerx ATAK Terminal on a Windows 10 or 11
  PC with an Intel or AMD processor:
  `irm https://raw.githubusercontent.com/takwerx/atak-terminal/main/install.ps1 | iex`.
  The same commands as on the Mac, ATAK on the PC's GPU, a Start Menu and desktop icon,
  one taskbar button with ATAK's icon. No administrator needed where Windows Hypervisor
  Platform is already on; the installer says how to switch it on where it is not.
- Map tiles load several times faster. Android's Wi-Fi no longer detours through the
  emulator's network simulator: a small request inside Android went from about 800 ms to
  about 45 ms, downloads from 3-4 MB/s to your connection's own speed.
- The app's icon is ATAK's own. With a release ATAK it never was: those APKs rename their
  image files, and takwerx fell back to its own icon.
- After ATAK's first start, ATAK asks to load the Market once you have accepted its EULA;
  before, it could be asked too early and then not ask at all.
- `takwerx plugin` restarts ATAK for real, so a plugin it installs is loaded right away.
  ATAK never received the quit takwerx sent it; `takwerx down` and `takwerx atak` now stop
  it properly too.

On a Mac: `takwerx update`, then `takwerx restart`.

## 0.1.1 — 2026-09-27

- The window no longer quits when you click "..." on its side toolbar (the emulator's
  Extended Controls). The emulator ran from inside the app since 0.1.0 and looked for
  its built-in browser in the wrong place; its Location page, with the Google map,
  works now.
- After `takwerx update`, `takwerx restart` loads the new emulator build. takwerx tells
  you when Android is still running the previous one.
- `takwerx update` and the install line fetch the newest release, not whatever is on
  the development branch, and you are told about new releases: a notification from the
  app icon within a day, a line in the terminal until you update.

## 0.1.0 — 2026-09-26

Public beta. Google's Android Emulator on the Mac's GPU as the default runtime, ATAK
from your own APK, the TAKwerx Market plugin, the app icon in Applications and the
Dock, redroid in a VM as the LAN runtime.
