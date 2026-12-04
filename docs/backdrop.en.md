# Krul's portrait in a conversation

[Русский](backdrop.ru.md) · [Download Sorvelune](https://rtokin.github.io/Sorvelune/)

Start with the client that already holds your conversation. The web app opens cloud tasks. The Codex CLI works with local projects. Switching shortcuts does not move a conversation between the two. [Local work and Codex Cloud](https://help.openai.com/en/articles/20001275-chatgpt-work-and-codex)

## Mac desktop app

Open `Install.command`, choose **Show the portrait in the Mac Codex window**, then open **Codex - Krul Tepes** from your user's Applications folder. The equivalent Terminal command is `./Install.command install portrait`.

This option requires the installed desktop client. OpenAI offers the Mac download for Apple Silicon. On Intel Macs, use the browser or a working Codex CLI installation in kitty. [OpenAI desktop download](https://learn.chatgpt.com/docs/app)

The portrait sits on the right and fades away near the composer. The app's own translucency setting applies to its sidebar. Sorvelune draws a translucent layer over the window, so the picture can tint the text beneath it. Clicks, scrolling and selection go through to Codex. The portrait disappears when you switch apps or shrink the window below 640 × 390 points. Run `./Install.command restore portrait` to remove it and keep the intro launcher. [Codex appearance settings](https://developers.openai.com/codex/app/settings/#appearance)

## Linux desktop app

For the same effect as Windows, use an **X11 session with a compositor**. Run `echo "$XDG_SESSION_TYPE"` to check your session. Install the official Linux desktop app that provides the `chatgpt` command, plus Python Xlib and Pillow. On Ubuntu and Debian the packages are `python3-xlib` and `python3-pil`. [Official Linux desktop download](https://learn.chatgpt.com/docs/linux/linux-app)

In the extracted `Sorvelune-Linux` directory, run `python3 install.py install codex --target x11`, then open **Codex - Krul Tepes** from your applications menu. While the window has focus, Sorvelune puts the image beneath it and reduces the window's opacity. The effect applies to the whole window, including other views you open within it. Minimizing the window or switching to another app restores its original opacity. Run `python3 install.py restore codex` to remove the launcher and backdrop.

On **Wayland**, use the browser or kitty option below.

## In a browser

1. Extract the package for your system. On a Mac, open `Install.command` and choose **Backdrop for Codex Web (Chrome or Edge)**. On Linux, run `python3 install.py install codex --target web` in the extracted `Sorvelune-Linux` directory.
2. The installer prints the extension directory. Open `chrome://extensions` in Chrome or Chromium, or `edge://extensions` in Edge. Turn on **Developer mode**, choose **Load unpacked**, and select the directory containing `manifest.json`. [Chrome's illustrated instructions](https://developer.chrome.com/docs/extensions/get-started/tutorial/hello-world#load-unpacked)
3. Refresh the tab that contains the task. The portrait appears automatically on a Codex task under `chatgpt.com/codex/…`. If your cloud conversation opens as an ordinary ChatGPT conversation, click Sorvelune in the Extensions menu to turn it on for that conversation.

The picture is bundled with the extension. The extension uses the tab's address to select the view. Its code sends no messages, pictures or URLs to a server. To remove the picture, disable Sorvelune on the Extensions page and reload the tab. To uninstall, choose **Remove** on that page before restoring the component with the installer.

## In a local terminal

Install **kitty 0.36 or later** and the **Codex CLI**. Your usual terminal keeps its current settings. Sorvelune launches a separate kitty window where the reply text sits directly on the portrait. The question and composer keep their own background panels. [kitty background images](https://sw.kovidgoyal.net/kitty/conf/#opt-kitty.background_image) · [Codex CLI guide](https://developers.openai.com/codex/cli/)

![A test conversation in the real Codex CLI on Linux, with the reply drawn over Krul's portrait](preview/kitty-conversation.png)

- **macOS.** In the extracted `Sorvelune` directory, run `./Install.command install terminal`. Open `Codex CLI - Krul Tepes.command` from your user's Applications folder. To remove it, run `./Install.command restore terminal`.
- **Linux.** In `Sorvelune-Linux`, run `python3 install.py install codex --target kitty`. Open **Codex - Krul Tepes** from the applications menu. Run `python3 install.py restore codex` to remove that launcher.

## Windows

Open `Sorvelune-Setup.exe`, choose **Create themed Codex shortcut**, then **Apply selection**. Open **Codex - Krul Tepes**. Windows places the picture beneath the app window. Use **Restore previous appearance** in the installer to remove it.

## What we tested in 1.1.0

We opened the official apps on macOS and Ubuntu without signing in. The Mac check verified the portrait's position above the active app. On X11 we verified the opacity change and its restoration. A separate test window received clicks through the portrait. The screenshot above shows a real Codex CLI session with a test conversation. The extension tests used Chromium with a local conversation page. A signed-in cloud conversation was outside that test. [Checks with OpenAI's desktop apps](https://github.com/rtokin/Sorvelune/actions/runs/47433272298) · [Package builds and tests](https://github.com/rtokin/Sorvelune/actions/runs/47433272322)
