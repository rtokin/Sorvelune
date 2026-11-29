# Sorvelune

[Русский](../README.md)

Sorvelune adds a burgundy Windows palette, a stained-glass wallpaper, and a short Codex intro. Run **Sorvelune Setup.exe** and select **Install Sorvelune**. Start the official ChatGPT desktop app with Codex from **Codex - Sorvelune** on your desktop. Esc skips the intro.

The installer targets Windows 10 (build 19041 or later) and Windows 11, x64 or ARM64. It verifies and runs Microsoft's WebView2 bootstrapper when the runtime is missing. The bootstrapper needs an internet connection.

Use **Choose a video** for MP4 or WebM up to 128 MB. The video plays muted for up to 30 seconds. **Edit CSS** opens the intro stylesheet. **Reset to Sorvelune** restores the default animation and moves your edits to `custom-backups`. **Restore previous appearance** restores the saved Windows settings and removes the desktop shortcut.

Sources are grouped by purpose. `app/setup` contains the installer, `app/launcher` contains the intro host and Codex integration, and `app/desktop` contains the shell settings. Artwork, intro styles and Codex themes live under `design`.

To build, run `.\scripts\build-setup.ps1` from the root on Windows with the .NET 10 SDK. The installer is written to the project root. See the [customization guide](styling.md) and [Git commands](github.md) for filenames and examples.
