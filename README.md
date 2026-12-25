# Forza Horizon 6 Autoskip

[![Release](https://img.shields.io/github/v/release/flikzzio/forza-horizon-6-autoskip?label=release)](https://github.com/flikzzio/forza-horizon-6-autoskip/releases/latest)
[![Tests](https://github.com/flikzzio/forza-horizon-6-autoskip/actions/workflows/tests.yml/badge.svg)](https://github.com/flikzzio/forza-horizon-6-autoskip/actions/workflows/tests.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

Skip the Forza Horizon 6 (FH6) intro and start menus. Press **Play** in Steam and go straight to your car: this small script skips the studio logo video and presses Enter on the **Start Game** and **Continue** screens for you.

[![Watch the 20-second video: from Play to the garage](.github/preview.jpg)](https://www.youtube.com/watch?v=fFeSY3_GAkw)

## Install

1. Close the game.
2. Open **PowerShell** from the Start menu and paste:

```powershell
irm https://raw.githubusercontent.com/flikzzio/forza-horizon-6-autoskip/main/install.ps1 | iex
```

It asks if you want to skip the logo video too, then sets the game's Launch Options for you. Steam closes and opens again once. After that, press **Play** as usual. No admin rights are needed.

**Prefer clicking?** Download the zip from the [latest release](https://github.com/flikzzio/forza-horizon-6-autoskip/releases/latest), extract it and double-click **Install.cmd**. It does the same thing.

To update, install again.

> [!NOTE]
> Windows may warn you about a file from the internet. The scripts are plain text, so you can open them in Notepad and read them first.

<details>
<summary>Install by hand</summary>

Save [`ForzaAutoStart.ps1`](ForzaAutoStart.ps1) in a folder you will keep, then put this in Launch Options with your own path:

```
powershell -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "C:\ForzaAutoskip\ForzaAutoStart.ps1" -SkipIntro %command%
```

Leave out `-SkipIntro` to keep the logo video. The installer writes this same line. It keeps any other Launch Options you have, and saves a backup of Steam's settings file next to it as `localconfig.vdf.autoskip.bak`.

</details>

## Will it work on my PC?

| | |
|---|---|
| **Windows** | 10 or 11, nothing extra to install |
| **Game** | Steam version. For the Xbox app version, see below |
| **Screen** | Made for 16:9, 16:10, 4:3 and ultrawide, fullscreen or windowed, at least 1000 pixels wide |
| **Language** | Any. It looks at colours and shapes, not text |

Tested with the real game on one PC, fullscreen in 4K. Windowed mode and other screen shapes have only been tested with stand-in menus. If yours doesn't work, please [open an issue](https://github.com/flikzzio/forza-horizon-6-autoskip/issues/new/choose).

**Xbox app version (untested):** run `ForzaAutoStart.ps1` first, then start the game within 4 minutes.

## The logo video

The script renames `T10_MS_Combined.bk2` to `T10_MS_Combined.bk2.off` in the game's two video folders, `media\UI\Videos` and `media\UI\Videos\hires`. Nothing is deleted. If a game update brings the video back, the script turns it off again at the next launch.

To get the video back, remove `-SkipIntro` from the Launch Options and start the game once, or [uninstall](#uninstall).

This changes files in the game folder. I don't know of any official statement on whether that's allowed, so choose **N** during setup if you'd rather not. The warning text and loading screens still appear. With the Xbox app version the video isn't skipped.

## If the installer can't set the Launch Options

It shows the line and copies it for you. In Steam, right-click **Forza Horizon 6 > Properties > General**, click the **Launch Options** box and press **Ctrl+V**. This can happen if you haven't started the game on this PC yet.

## If it doesn't press anything

1. Open `%LOCALAPPDATA%\ForzaAutoskip\last-launch.log`. It says what the script saw.
2. Make sure the game is the active window. The script never presses keys in other windows.
3. Still stuck? Add `-PressAnywayAfter 45` just before `%command%`. If no menu is recognised within 45 seconds of the game window opening, the script presses Enter anyway, 4 times at most. Raise the number if your PC loads slowly.

## How it works

- The game starts before the script looks for menus, so a problem there can't stop it from launching.
- Twice a second, the script looks at the lower left of the game window for the two menus. The picture stays in memory: nothing is saved or sent.
- It stops once the game is loading, or after 4 minutes.
- Apart from the optional video rename, it doesn't change game files. It doesn't read the game's memory.
- It stays open in the background until you quit, so Steam keeps showing the game as running.

## Uninstall

Paste this into PowerShell, or run **Uninstall.cmd** from the zip:

```powershell
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/flikzzio/forza-horizon-6-autoskip/main/install.ps1))) -Uninstall
```

It clears the Launch Options, puts the logo video back and removes the script. If you delete the script by hand instead, clear the **Launch Options** too, or Steam can't start the game.

## Notes

A game update that redesigns the menus can break this. It is an unofficial fan tool, not connected to Microsoft, Xbox, Playground Games or Valve. Use it at your own risk.

[MIT License](LICENSE)
