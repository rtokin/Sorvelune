# Sorvelune · Krul Tepes

A manga portrait comes into view first. Pink hair, gold carving and the velvet behind Krul's throne gradually fill the frame. Four seconds later, Codex opens. Press Esc to skip the portrait intro.

**[Download for Windows, macOS or Linux](https://rtokin.github.io/Sorvelune/)** · [GitHub Releases](https://github.com/rtokin/Sorvelune/releases) · [Русский](../README.md)

![Krul on the throne in the closing frame of the intro](preview/krul-intro.jpg)

## Choose a package

| Platform | Release asset | What you get |
| --- | --- | --- |
| Windows 10 (build 19041+) or 11, x64 or ARM64 | `Sorvelune-Setup.exe` | Animated Codex shortcut, chat backdrop, Velvet and Paper palettes, wallpaper, Start and taskbar accent, full and empty Recycle Bin icons. |
| macOS 14+ | `Sorvelune-macOS.zip` | A WebKit intro that opens your installed Codex app, palettes with Mac fonts, and static desktop wallpaper. |
| Linux with Python 3.8+ | `Sorvelune-Linux.tar.gz` | An application menu entry for Codex Web or the local Codex CLI. GNOME also supports wallpaper and a pink accent on versions that expose that setting. |

Desktop styling and the Codex launcher install independently. The picture behind the conversation uses a Windows-specific helper. On macOS, the artwork appears in the intro and on the desktop. On Linux the web launcher plays the artwork in your browser, while the CLI launcher uses a short terminal title.

### Windows

Open the EXE, select **Style Windows**, **Create themed Codex shortcut**, or both. **Velvet** pairs light text with a dark plum background. **Paper** uses wine accents on a warm ivory background. Select **Apply selection**, then open **Codex - Krul Tepes** from the desktop. If Codex was running, quit it once to load its new palette.

Install the official Codex app to use the shortcut. The unsigned installer uses Microsoft's signed WebView2 bootstrapper if the launcher needs the runtime. Windows-only styling works without WebView2. Choose **Restore previous appearance** to undo the selected components, or **Reset to Krul Tepes** to recover the bundled intro after adding your own video or CSS. [Installer screenshot](preview/setup-en.png)

### macOS

Extract the ZIP, then open `Install.command` inside the `Sorvelune` folder. Choose the launcher, the wallpaper, or both. Open **Codex - Krul Tepes** from `~/Applications`. Automatic palette installation requires Python 3.9+ and a compatible Codex desktop app. The installer's palette options also copy an import string for Codex appearance settings. To restore both components, run `./Install.command restore both` in the extracted folder. [Mac setup guide](../app/macos/README.md)

### Linux

From a terminal in the download directory:

```sh
tar -xzf Sorvelune-Linux.tar.gz
cd Sorvelune-Linux
python3 install.py install codex
```

The default launcher opens Codex Web. If you have the local Codex CLI, use `python3 install.py install codex --target cli` instead. For GNOME wallpaper, run `python3 install.py install desktop` from your desktop session. To roll back, run `python3 install.py restore both`. All three commands run as your usual user. [Linux setup guide](../app/linux/README.md)

## Install with Codex

> Download Sorvelune from https://github.com/rtokin/Sorvelune/releases/latest. Choose the package for my computer and check its SHA-256 against SHA256SUMS.txt from the same release. Install only the Krul Tepes launcher. Show me how to open it and how to restore my previous settings.

For a Windows checkout, the command is `.\scripts\install\install.cmd install codex`. Use `windows` for the desktop alone or `both` for both components.

## Make your own edition

A close crop works well in the intro. For a reading surface, move the face to one side and give the text a quiet background. The authoring guide walks through both using one photograph, includes a local image-preparation tool, and gives you a request you can paste into Codex. [Create a theme from your photograph](authoring.en.md)

[Software license](../LICENSE) · [Artwork and font credits](../design/art/CREDITS.md)
