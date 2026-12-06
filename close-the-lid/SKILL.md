---
name: close-the-lid
description: Keep a laptop running (no sleep) when its lid is closed, on macOS, Linux (systemd) or Windows, and restore normal sleep behavior afterwards. Use when the user wants to close the lid and keep a long-running task, download, remote session or server going.
---

# Close the Lid

Help the user keep their laptop awake after the lid is closed, and undo that change when they are done.

## Before you start

- Confirm the operating system. If it is unknown, ask one question: "Which OS is the laptop running: macOS, Linux or Windows?"
- Confirm whether the laptop will run on battery or on power. Keeping a closed laptop awake on battery drains it quickly.
- Warn the user: a closed laptop can overheat, especially in a bag or on a soft surface. Keep it on a hard, ventilated surface.
- Tell the user how to restore the setting (given in each section below). Do not leave the setting changed without telling them.

## macOS

Lid-close sleep is controlled by `pmset`. `caffeinate` does **not** stop lid-close sleep on battery, so use `pmset`.

Disable sleep on lid close (both battery and power adapter):

```bash
sudo pmset -a disablesleep 1
```

Check the current value:

```bash
pmset -g | grep -i disablesleep
```

Restore normal sleep:

```bash
sudo pmset -a disablesleep 0
```

If the user prefers a GUI, the Amphetamine app (Mac App Store) has a "closed-display mode" that works while the laptop is on power.

## Linux (systemd)

Tell systemd-logind to ignore the lid switch. Edit `/etc/systemd/logind.conf` (as root) and set:

```ini
HandleLidSwitch=ignore
HandleLidSwitchExternalPower=ignore
HandleLidSwitchDocked=ignore
```

Apply the change:

```bash
sudo systemctl restart systemd-logind
```

Restore the defaults by removing those three lines (or setting them back to `suspend`) and running the same restart command.

Note: restarting `systemd-logind` can disconnect graphical sessions on some desktops. Save work first.

## Windows

Set the lid-close action to "Do nothing" for the active power plan, from an elevated PowerShell:

```powershell
powercfg /setacvalueindex SCHEME_CURRENT SUB_BUTTONS LIDACTION 0
powercfg /setdcvalueindex SCHEME_CURRENT SUB_BUTTONS LIDACTION 0
powercfg /setactive SCHEME_CURRENT
```

`LIDACTION 0` means "Do nothing"; `setacvalueindex` applies on power and `setdcvalueindex` applies on battery.

Or use the GUI: Control Panel → Hardware and Sound → Power Options → Choose what closing the lid does → set both columns to "Do nothing".

Restore the default (sleep) with `LIDACTION 1`, using the same three commands, or set it back in the GUI.

## Verify

After changing the setting, tell the user how to check it (`pmset -g` on macOS, `grep Handle /etc/systemd/logind.conf` on Linux, or the Power Options page on Windows), and ask them to close the lid briefly and confirm the work keeps running.

## When done

Remind the user to restore normal sleep behavior with the matching command above. Offer to do it for them if they ask.
