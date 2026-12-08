# Omarchy + Caelestia

Run Caelestia on Omarchy and switch between the two desktop shells in the same Hyprland session. Omarchy starts at login. Caelestia uses an isolated Quickshell build under your home directory, so the package that powers Omarchy stays installed.

[![Looping demo of the Omarchy and Caelestia shell switch and Nexus menus](docs/media/shell-swap-demo.gif)](docs/media/shell-swap-demo.mp4)

[Open the full-resolution MP4](docs/media/shell-swap-demo.mp4)

![Omarchy settings in the Caelestia Nexus sidebar](docs/media/nexus-omarchy.png)

## Install

Clone this repository, then run the installer from a terminal in your Omarchy desktop:

```bash
git clone https://github.com/Z3roPath/omarchy-caelestia-kit.git
cd omarchy-caelestia-kit
./install.sh
```

The command may ask for your password to install missing build dependencies through Pacman. Run the installer as your normal desktop user. There is no need to sign out or reboot.

The first build needs Internet access and several GB of free disk space. It compiles pinned versions of Caelestia, a separate Quickshell, and their native plugins. The installer prints the build log path. It installs the finished runtime in `~/.local/opt/caelestia-vm`, backs up configs before changing them, and returns to Omarchy when finished.

| Option | Behavior |
| --- | --- |
| `./install.sh --shell-only` | Install the shell, Nexus integration, and shared shortcuts. |
| `./install.sh --reuse-runtime` | Reapply local settings using an existing kit runtime. |
| `./install.sh --skip-packages` | Use dependencies you already installed. |

The standard install also applies **Tokyo Night**, rounded Hyprland corners, Kitty’s animated cyan cursor, a Powerline Bash prompt through Starship, and the animated ORBIT Fastfetch layout. Fastfetch animates when you type `fastfetch` in interactive Bash. Existing shells pick up the prompt and Fastfetch changes when you open a new tab.

## Switch shells and open Nexus

| Shortcut | In Caelestia | In Omarchy |
| --- | --- | --- |
| **Super + Alt + Shift + C** | Switch to Omarchy | Switch to Caelestia |
| **Super + Space** | App launcher | Omarchy menu |
| **Super + Alt + Space** | App launcher | Apps |
| **Super + Esc** | Session menu | System menu |
| **Super + Ctrl + Alt + D** | Dashboard | Calendar |
| **Super + Shift + Alt + ,** | Notification sidebar | Notification history |
| **Super + Ctrl + L** | Caelestia lock | Omarchy lock |

Open Caelestia’s Nexus settings and choose **Omarchy** in the sidebar. To jump there from a terminal:

```bash
~/.local/opt/caelestia-vm/run-private ipc call nexus openOmarchy
```

### Omarchy tools in Nexus

- **Install** browses Omarchy’s packaged catalog, including Arch packages, AUR, editors, terminals, browsers, services, and style.
- **AI** opens the Desktop and CLI lists. The catalog uses Omarchy’s availability checks and marks software that is already installed.
- **All Omarchy menu options** browses the stock Super + Space tree. Dynamic providers and actions that need Omarchy’s UI hand off to the native menu. The kit reads the packaged menu definition, so personal Omarchy menu extensions appear in the native menu.
- **Appearance, bar, and dock** expose Omarchy’s theme, font, corners, workspace layout, bar position and background, and dock position and visibility. Omarchy settings use its own commands. Caelestia’s colors and layout stay under its regular Nexus pages.

![Install catalog in Nexus](docs/media/nexus-install.png)

![Desktop and CLI sections in the AI catalog](docs/media/nexus-ai.png)

## Compatibility

The reference setup runs on an **ARM64 Omarchy VM** with **Hyprland 0.57.2**, the Lua-based Hyprland configuration, **Qt 6.12**, and **Caelestia 2.5.0**. The installer targets `aarch64` and `x86_64`, but an end-to-end installation on a fresh x86_64 machine has not been tested. Use a current Omarchy installation with working Pacman repositories and stock Quickshell. The build relies on system Qt and may need to be rebuilt after a Qt upgrade.

The shell switch is scoped to the current graphical session. Only the active shell owns the panels and notification service. If the Caelestia service exits, the kit asks Hyprland to restore Omarchy. It refuses to swap while the compositor is locked. The live switch, both menu paths, and the lock IPC were tested on the ARM64 VM. Password authentication and suspend/resume were not exercised.

A normal dependency install needs working privilege elevation in a local terminal. If you are using a managed VM where `sudo` is disabled, the dependency installation will need to be provided by its administrator or replaced with an equivalent local build environment.

## Roll back

Keep the repository until you have finished testing. To restore the last installation’s profiles and runtime, run this in your desktop session:

```bash
./rollback.sh
```

You can also pass a specific backup directory printed by the installer. Backups live under `${XDG_STATE_HOME:-$HOME/.local/state}/omarchy-caelestia-kit/`. Rollback saves the replaced files in a separate directory and leaves system build dependencies installed. Preserve a private copy of your backup if it contains anything you do not want to publish.

## Source and license

The Nexus patch builds on [Caelestia Shell](https://github.com/caelestia-dots/shell), licensed GPL-3.0-only. Upstream projects are fetched during installation. The repository contains the integration code, reusable configs, screenshots, and the demo, with no packaged binaries or account credentials.
