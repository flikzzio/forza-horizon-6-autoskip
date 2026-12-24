# Forza Horizon 6 Autoskip

A small PowerShell script that gets you from Steam's Play button into Forza Horizon 6 without touching the keyboard. It waits for the **Start Game** and **Continue** screens and presses Enter on each one.

## Setup

1. Download [`ForzaAutoStart.ps1`](ForzaAutoStart.ps1) and put it in a folder you will keep, for example `C:\ForzaAutoStart`.
2. In Steam, right-click **Forza Horizon 6 > Properties > General**.
3. Paste this into **Launch Options**, with your own path:

```
powershell -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "C:\ForzaAutoStart\ForzaAutoStart.ps1" %command%
```

4. Press **Play** as usual.

You can also run the script on its own. It then asks Steam to start the game.

## How it works

- It starts the game first, so a problem in the script can't stop the game from launching.
- It takes a small capture of the lower left of the game window twice a second and recognises the two menus by their colours. Nothing is saved or sent anywhere.
- It only presses Enter while the game is the active window, and brings the game to the front once.
- It stops when the game starts loading, after 12 presses, or after 240 seconds (change this with `-MaxSeconds`).
- It stays open in the background until you close the game, so Steam keeps showing it as running.
- It doesn't change game files or read the game's memory.

## Requirements and limits

- Windows with Windows PowerShell 5.1 (included in Windows 10 and 11) and the Steam version of the game.
- Tested on one PC with a 4K 16:9 screen. Other sizes may work, but ultrawide screens, HDR or colour filters may stop it recognising the menus.
- A game update that changes the menus can break it.

If it doesn't press anything, look at `last-launch.log` next to the script. To remove it, clear the Launch Options and delete the folder.

This is an unofficial fan tool, not connected to Microsoft, Xbox, Playground Games or Valve. Use it at your own risk.

## License

[MIT](LICENSE)
