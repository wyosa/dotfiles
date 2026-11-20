# Manual steps

What the scripts cannot do. Go through this once on a new Mac, after `chezmoi apply`.

## After install

- Install the apps that have no cask: qBittorrent (Homebrew disabled its cask), Orca,
  Dolphin Anty, GeeLark.
- Grant Accessibility, Input Monitoring and Screen Recording when apps ask.
- Approve LuLu and Tailscale, turn on FileVault.
- Log out and back in.

## Privacy scripts, for reference

| Script | Undo | Needs |
| --- | --- | --- |
| `macos/defaults.sh` | `macos/defaults-revert.sh` | sudo; Full Disk Access for the Safari keys |
| `macos/launchd-disable.sh` | `macos/launchd-disable-revert.sh`, then reboot | SIP off; preview with `--dry-run` |
| `shell/telemetry-tools.sh` | `shell/telemetry-tools-revert.sh` | — |
| `shell/telemetry.env` | delete the `source` line in `~/.zshenv` / `conf.d/telemetry.fish` | — |

chezmoi runs the three scripts whenever they change. Each one is safe to rerun, and the reverts
restore the values from before the first run (saved in `~/.local/state/dotfiles/`).
`telemetry.env` reaches shells only: apps started from the Dock or Finder do not see it.

## System Settings

- **Apple Intelligence & Siri**: turn off Apple Intelligence and Siri. Also open *Siri responses*
  and *About Siri, Dictation & Privacy* and switch off *Improve Siri & Dictation*.
- **Spotlight**: turn off results from the web and Siri/Apple suggestions, and *Help Apple
  improve Search*. The exact names change between macOS versions; anything that sends queries
  to Apple goes.
- **Privacy & Security → Analytics & Improvements**: check that every switch is off (the script
  sets *Share Mac Analytics* and *Share with app developers*; *Improve Siri & Dictation* and
  *Share iCloud Analytics* are separate).
- **Privacy & Security → Location Services → System Services → Details**: turn off everything
  you do not need. Keep *Find My Mac* and *Setting time zone* if you use them.
- **Privacy & Security → Apple Advertising**: turn off *Personalized Ads*.
- **Privacy & Security → Full Disk Access**: add Ghostty, then rerun `macos/defaults.sh` so the
  Safari keys and `systemsetup` can be written.

## LuLu

Keep *Allow Apple programs* on (otherwise every system process asks for permission), and add
**Block** rules for these daemons instead. Explicit rules win over that default.
*LuLu → Rules → +*, pick the path, action *Block*, any endpoint:

| Daemon | Path |
| --- | --- |
| analyticsd | `/System/Library/PrivateFrameworks/CoreAnalytics.framework/Support/analyticsd` |
| SubmitDiagInfo | `/System/Library/CoreServices/SubmitDiagInfo` |
| rtcreportingd | `/usr/libexec/rtcreportingd` |
| ecosystemanalyticsd | `/System/Library/PrivateFrameworks/EcosystemAnalytics.framework/Support/ecosystemanalyticsd` |
| geoanalyticsd | `/System/Library/PrivateFrameworks/GeoAnalytics.framework/geoanalyticsd` |
| feedbackd | `/usr/libexec/feedbackd` |
| parsecd | `/System/Library/PrivateFrameworks/CoreParsec.framework/parsecd` |
| parsec-fbf | `/System/Library/PrivateFrameworks/CoreParsec.framework/parsec-fbf` |
| adprivacyd | `/usr/libexec/adprivacyd` |
| promotedcontentd | `/usr/libexec/promotedcontentd` |
| suggestd | `/System/Library/PrivateFrameworks/CoreSuggestions.framework/Versions/A/Support/suggestd` |

Paths are from macOS 26.7; the full label → binary list is in `macos/launchd-disable.list`
(look up a path with `plutil -extract ProgramArguments.0 raw /System/Library/Launch*/<label>.plist`).
Never block `trustd`, `cloudd`, `softwareupdated`, `mDNSResponder` or `nsurlsessiond`: certificate
checks, iCloud, updates and DNS stop working.

## DNS

Point DNS at your own filter: AdGuard Home on the home server, or NextDNS.

- AdGuard Home: *System Settings → Network → Wi-Fi → Details → DNS*, replace the servers with the
  AdGuard Home address. Do the same for any wired interface.
- NextDNS: in the NextDNS dashboard, *Setup → Apple*, download the configuration profile and
  install it in *System Settings → General → Device Management* (encrypted DNS on every network).

Tailscale overrides DNS while connected if *Use Tailscale DNS* is on: set the same resolver in the
Tailscale admin console, or turn that option off.

## SIP (only for launchd-disable.sh)

1. Shut down, hold the power button, choose *Options* → Recovery, open Terminal from the
   *Utilities* menu, run `csrutil disable`, restart.
2. Run `~/.dotfiles/macos/launchd-disable.sh` (or `chezmoi apply`, which runs it).
3. Decide whether to turn SIP back on (`csrutil enable` in Recovery). SIP protects the system
   from malware; with it on, check that the services stay disabled with
   `launchctl print-disabled system` and `launchctl print-disabled gui/$(id -u)`.
