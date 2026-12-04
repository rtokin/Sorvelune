# Krul Tepes для Linux

Портрет Крул можно поместить под перепиской в настольном Codex в сеансе X11, в браузере или в отдельном окне терминала kitty. В GNOME можно также сменить обои. Установщик работает в домашней папке. Откройте терминал от своего имени, без `sudo`. Нужны Linux с графической сессией и Python 3.8 или новее.

## Установка

Скачайте `Sorvelune-Linux.tar.gz` и `SHA256SUMS.txt` из одного релиза в одну папку. Выполните проверку и продолжайте распаковку после строки `Sorvelune-Linux.tar.gz: OK`.

```sh
sha256sum --ignore-missing -c SHA256SUMS.txt
tar -xzf Sorvelune-Linux.tar.gz
cd Sorvelune-Linux
python3 install.py install both
```

Команда `install desktop` применит обои для дневного и ночного режимов GNOME и выберет розовый акцент, если эта версия GNOME поддерживает его. Для настройки нужны `gsettings` и доступ к сеансу пользователя. Команда `install codex` установит ярлык и подготовит файлы фона для браузера.

## Фон в настольном Codex на X11

Для этого способа нужен официальный пакет ChatGPT для Linux с командой `chatgpt` и графический сеанс X11 с композитором. В настройках системы тип сеанса часто называется Xorg. Проверить его можно командой `echo "$XDG_SESSION_TYPE"`. В сеансе Wayland используйте браузер или kitty.

1. Проверьте библиотеки командой `python3 -c "import Xlib, PIL"`. В Debian и Ubuntu пакеты называются `python3-xlib` и `python3-pil`. Если их нет, установите через менеджер пакетов вашей системы.
2. Выполните `python3 install.py install codex --target x11` в той графической сессии, в которой будете работать. Установщик проверит клиент, оконный менеджер и композитор. В Openbox этот режим проверен с picom.
3. Откройте **Codex - Krul Tepes**. Переключитесь в Codex внутри окна ChatGPT и откройте нужную переписку. Портрет просвечивает под всем активным окном, включая боковую панель. При переходе в другую программу окно возвращает прежнюю непрозрачность. Закрытие окна завершает эффект. Окно с непрозрачностью, которую уже настроила другая утилита, сохраняет своё оформление.

Чтобы убрать фон и ярлык, выполните `python3 install.py restore codex` из того же графического сеанса.

## Фон в Codex Web

Подойдёт Chrome, Chromium или Edge версии 120 и новее.

1. Выполните `python3 install.py install codex`. Запомните путь после **Extension folder**. Обычно это `~/.local/share/sorvelune/browser-backdrop`. При заданном `XDG_DATA_HOME` установщик покажет фактический путь.
2. Откройте `chrome://extensions` в Chrome или Chromium, либо `edge://extensions` в Edge. Используйте тот профиль, из которого входите в Codex. Включите **Режим разработчика**, нажмите **Загрузить распакованное расширение** и выберите указанную папку. В системном диалоге сочетание Ctrl+L позволяет вставить полный путь.
3. Откройте **Codex - Krul Tepes** из меню приложений или перезагрузите уже открытую вкладку Codex Web. Заставку ярлыка можно пропустить клавишей Esc. На страницах переписки в разделе `/codex` портрет включается автоматически. Если задание открылось по адресу `https://chatgpt.com/c/…`, нажмите значок Sorvelune на панели расширений. Повторный щелчок уберёт фон из этого чата.

По умолчанию ярлык откроет браузер через `xdg-open`. Если для Codex вы используете другой браузер, выполните, например, `python3 install.py install codex --browser chrome`. Также доступны `chromium` и `edge`. При нескольких профилях загрузите расширение в тот, где открывается переписка. После обновления пакета нажмите кнопку обновления расширения на странице расширений и перезагрузите вкладку.

## Фон в Codex CLI

Для работы с локальными проектами проверьте `codex --version` и `kitty --version` в терминале. Понадобятся Codex CLI и kitty 0.36 или новее. Выполните:

```sh
python3 install.py install codex --target kitty
```

Ярлык откроет отдельное окно kitty. Под текстом с обычным фоном терминала будет виден портрет. Элементы, для которых сам Codex задаёт сплошную заливку, сохраняют свой цвет. Настройки этого окна передаются при запуске. Остальные терминалы продолжают использовать вашу тему. [Как kitty рисует фоновое изображение](https://sw.kovidgoyal.net/kitty/conf/#opt-kitty.background_image)

Для подсветки «Бархат» в вашем обычном терминале выберите:

```sh
python3 install.py install codex --target cli
```

Ярлык откроет терминал с коротким титром и запустит CLI с подсветкой «Бархат». Чтобы открыть текущий каталог с той же подсветкой из своего терминала, используйте `codex -c 'tui.theme="krul-tepes"'`. Тема лежит в `$CODEX_HOME/themes/krul-tepes.tmTheme`, обычно это `~/.codex/themes/krul-tepes.tmTheme`. Чтобы вернуть браузерный вариант ярлыка, выберите `--target web`.

## Возврат

```sh
python3 install.py restore both
```

Подставьте `desktop` или `codex` вместо `both`, чтобы вернуть один компонент. Установщик запоминает цвета и обои перед первым применением. Если после установки вы сами выбрали другие обои или отредактировали ярлык, при возврате они сохранятся. Файлы комплекта и копия установщика для возврата остаются в `~/.local/share/sorvelune/releases/`, запись настроек в `~/.local/state/sorvelune/`. При заданных переменных XDG установщик использует соответствующие пользовательские каталоги.

Если вы включали фон в браузере, удалите Sorvelune на странице расширений и перезагрузите вкладку Codex. Можно в любой момент просто выключить расширение на той же странице.

## English

Download Sorvelune-Linux.tar.gz and SHA256SUMS.txt from the same release into one directory. Verify the checksum and look for `Sorvelune-Linux.tar.gz: OK` before extracting the archive. Python 3.8 or later is required. Run the installer from a terminal in your own graphical session. Use `python3 install.py install desktop` for the GNOME wallpaper and supported pink accent, or `python3 install.py install codex` for the launcher alone. GNOME requires GSettings. Other desktops can use the launcher with a freedesktop-compatible application menu.

For the **native desktop app on X11**, install the official ChatGPT Linux package and check that `chatgpt` is on PATH. The launcher needs Python Xlib and Pillow (Debian and Ubuntu: `python3-xlib` and `python3-pil`), a compositing EWMH window manager and a 24-bit X11 screen. Run `python3 install.py install codex --target x11`, open **Codex - Krul Tepes** and choose Codex in the ChatGPT window. The portrait sits behind the full active window, including its sidebar. Switching away restores its opacity. Openbox with picom was tested. On Wayland, choose the web or kitty launcher.

For the portrait behind a **Codex Web** conversation, use Chrome, Chromium or Edge 120 or later.

1. Run `python3 install.py install codex`. Copy the path printed after **Extension folder**. It normally ends in `.local/share/sorvelune/browser-backdrop`.
2. Open `chrome://extensions` in Chrome or Chromium, or `edge://extensions` in Edge, in the profile you use for Codex. Turn on **Developer mode**, choose **Load unpacked** and select that folder.
3. Open **Codex - Krul Tepes** or reload your existing Codex Web tab. Conversation pages under `/codex` get the portrait automatically. If a cloud task opens as a `https://chatgpt.com/c/…` conversation, click the Sorvelune icon in the extensions menu. Click again to remove the portrait from that chat. The default launcher uses `xdg-open`. To choose a different browser, reinstall the launcher with `--browser chrome`, `chromium` or `edge`. After upgrading the package, click **Reload** on the extensions page and refresh your Codex tab.

For a **local CLI conversation with the portrait**, install Codex CLI and kitty 0.36 or later, then run `python3 install.py install codex --target kitty`. The shortcut sets the picture for its own terminal window. Codex panels that draw a solid background keep that fill. To use your regular terminal with just the syntax theme, choose `--target cli`. `NO_COLOR=1` skips the colored terminal title.

Run `python3 install.py restore both` to restore GNOME settings and remove the installed launcher, browser files and CLI theme. The installer preserves locally edited files. If you loaded the browser extension, remove it from the extensions page and reload Codex.
