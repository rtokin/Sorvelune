# Sorvelune · Krul Tepes

Apply the Krul Tepes theme to Windows, Codex or both. Each component has its own controls and can be restored independently. [Русский](../README.md)

![Krul Tepes intro](preview/krul-intro.jpg)

## Install

[Installer screenshot](preview/setup-en.png)

1. Download **Sorvelune-Setup.exe** from Releases. Run it under the Windows account you want to personalize.
2. Select **Style Windows**, **Create themed Codex shortcut**, or both. Under Windows, choose whether to keep the current app mode or request dark or light apps. Under Codex, choose **Velvet** (dark, the default) or **Paper** (light).
3. Click **Apply selection**. Open **Codex - Krul Tepes** on your desktop. The manga portrait dissolves into Krul on the throne. Press Esc to skip the 3.9-second intro. If Codex was already running, quit it normally once and reopen it from the shortcut to load its new preferences.

Windows gets a wine-rose accent, themed full and empty Recycle Bin icons and the Sanguinem wallpaper. The installer preserves slideshows, Spotlight and solid backgrounds. The Windows shell switches to dark mode to display the accent on Start and the taskbar. The app mode only affects applications that follow the Windows preference.

The Codex shortcut opens your existing chats. The palette selects Segoe UI for text and Cascadia Mono for code. These settings belong to the Codex profile. The chat backdrop uses a separate window behind Codex while it is running. If automatic palette installation is unavailable, choose **Codex palettes**, copy the desired variant and import it in the matching dark or light card in Codex appearance settings. A manual import can be reverted from Codex settings.

Requires Windows 10 build 19041 or later or Windows 11 on x64 or ARM64. Install the official Codex desktop application to use the shortcut. The installer includes the launcher runtime. It downloads WebView2 with the signed Microsoft bootstrapper only if the Codex component needs it. Sorvelune Setup itself is unsigned.

## From a command prompt or Codex

From the repository root, run one command for the components you want.

```bat
.\scripts\install\install.cmd install both
.\scripts\install\install.cmd install windows -Apps Dark
.\scripts\install\install.cmd install codex -Palette Light
.\scripts\install\install.cmd verify
```

The script checks the executable against its SHA-256 file before running it. Place both release assets in the project root, or clone the public repository so the script can find its latest release through the GitHub origin. A source ZIP also accepts `-Repository OWNER/REPO`. For a private release, download both files while signed in. On a source checkout without a release, build the installer with `.\scripts\build-setup.ps1` using the .NET 10 SDK on Windows.

A request for Codex after publication:

> Download Sorvelune from https://github.com/OWNER/REPO. Verify the release checksum, then use scripts/install/install.cmd to install the Krul Tepes Windows and Codex components. Keep the current Windows app mode, use Velvet in Codex, check the exit code and desktop shortcut, and give me the restore command.

## Customize and restore

Use **Choose intro video** for a muted MP4 or WebM (up to 128 MiB, 30-second playback limit). **Edit intro CSS** opens a stylesheet in `%LOCALAPPDATA%\Sorvelune\WindowsKit\custom`. Select **Reset to Krul Tepes** to bring back the bundled intro. Your previous overrides are kept in `custom-backups`. Choose **Restore previous appearance** to restore the selected components from their pre-install snapshots.

```bat
.\scripts\install\install.cmd reset codex
.\scripts\install\install.cmd restore windows
.\scripts\install\install.cmd restore both
```

If you remove the installer, run `%LOCALAPPDATA%\Sorvelune\WindowsKit\Restore.cmd` to restore both components. Artwork and redistribution notes are in [CREDITS](../design/art/CREDITS.md).
