# Mei's Scoop Bucket

[![Tests](https://github.com/MeiFagundes/MeiScoopBucket/actions/workflows/ci.yml/badge.svg)](https://github.com/MeiFagundes/MeiScoopBucket/actions/workflows/ci.yml) [![Excavator](https://github.com/MeiFagundes/MeiScoopBucket/actions/workflows/excavator.yml/badge.svg)](https://github.com/MeiFagundes/MeiScoopBucket/actions/workflows/excavator.yml)

My personal bucket for [Scoop](https://scoop.sh), the Windows command-line installer.

## Install

```powershell
scoop bucket add mei https://github.com/MeiFagundes/MeiScoopBucket
```

Then install an app from the bucket, for example:

```powershell
scoop install mei/zapfast
```

## Apps

| Manifest | App | Architectures | Additional Info |
| --- | --- | --- | --- |
| `zapfast` | [ZapFast](https://zapfast.rocks), a lightweight native WhatsApp client | x64, ARM64 | Update with `scoop update zapfast`. Fresh per-user installs without existing or legacy configuration start with in-app update checks off. Scoop upgrades and uninstalls preserve [settings and app data](https://zapfast.rocks/settings-and-files/). |
| `mvoltplus` | [mVolt+](https://github.com/b00nz/mVolt), NVIDIA GPU tuning and monitoring | x64 | Scoop backs up profiles to `%LOCALAPPDATA%\mVoltPlus-ProfileBackups`. BIOS-override recovery data in `%PROGRAMDATA%\mVolt+\NativeLimits` is outside that backup and remains on disk after Scoop uninstall. See the [upstream guide](https://github.com/b00nz/mVolt/blob/main/docs/guide.md#files-and-logging). |
| `sidequest` | [SideQuest](https://github.com/SideQuestVR/SideQuest), desktop app for sideloading and managing apps on VR headsets | x64 | Uses the official Windows ZIP from [GitHub releases](https://github.com/SideQuestVR/SideQuest/releases) and adds a Start menu shortcut. Update with `scoop update sidequest`. |
| `persistentwindows` | [PersistentWindows](https://github.com/kangyu-california/PersistentWindows), restores window positions and sizes when display setups change | x64 | The Start menu shortcut disables in-app update checks. Use `scoop update persistentwindows` and `scoop uninstall persistentwindows`. The bundled `uninstall.bat` deletes your app data. |
| `ds5-bridge` | [DS5 Bridge](https://github.com/SundayMoments/DS5_Bridge), Windows companion for a wireless DualSense bridge | x64 | Installs the companion app. Set up [matching firmware](https://github.com/SundayMoments/DS5_Bridge#quick-start) separately on a Raspberry Pi Pico 2 W or Waveshare RP2350B-Plus-W. |

## Automation

- CI runs the template's Scoop tests on Windows PowerShell and PowerShell 7
  for pushes and pull requests, and can be started manually.
- Excavator checks for new releases every four hours and can be started
  manually. Automated updates use the Scoop template's bot identity.
- The template's issue and pull request handlers remain enabled.

## Contributing

Read Scoop's [contribution guide](https://github.com/ScoopInstaller/.github/blob/main/.github/CONTRIBUTING.md) and [app manifest documentation](https://github.com/ScoopInstaller/Scoop/wiki/App-Manifests).
Create manifests in `bucket/`, using `bucket/app-name.json.template` as a starting point.

Useful checks from the repository root:

```powershell
.\bin\checkver.ps1 zapfast
.\bin\checkhashes.ps1 zapfast
.\bin\test.ps1
```

The test suite requires Pester 5.2.0 or newer and BuildHelpers 2.0.1 or newer,
CI installs these dependencies automatically.
