-- Switch the desktop shell for this Hyprland session.
local caelestiaToggle = os.getenv("HOME") .. "/.local/opt/caelestia-vm/shell-toggle"
o.bind("SUPER + ALT + SHIFT + C", "Switch Omarchy / Caelestia", caelestiaToggle)
o.rebind("SUPER + CTRL + L", "Lock system", caelestiaToggle .. " lock")

-- Route shared shortcuts to the shell that owns the desktop.
o.rebind("SUPER + SPACE", "Launcher / Omarchy menu", caelestiaToggle .. " launcher")
o.rebind("SUPER + ALT + SPACE", "Apps", caelestiaToggle .. " apps")
o.rebind("SUPER + ESCAPE", "Session menu", caelestiaToggle .. " session")
o.rebind("SUPER + CTRL + ALT + D", "Dashboard / Calendar", caelestiaToggle .. " dashboard")
o.rebind("SUPER + SHIFT + ALT + comma", "Notification history", caelestiaToggle .. " notifications")
