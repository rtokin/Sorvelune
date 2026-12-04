# Krul Tepes для Linux

На GNOME Крул появляется на рабочем столе. На других оболочках можно поставить только ярлык **Codex - Krul Tepes**. Установщик работает в домашней папке. Откройте терминал от своего имени, без `sudo`. Нужны Linux с графической сессией и Python 3.8 или новее.

## Установка

Скачайте `Sorvelune-Linux.tar.gz` и `SHA256SUMS.txt` из одного релиза в одну папку. Выполните проверку и продолжайте распаковку после строки `Sorvelune-Linux.tar.gz: OK`.

```sh
sha256sum --ignore-missing -c SHA256SUMS.txt
tar -xzf Sorvelune-Linux.tar.gz
cd Sorvelune-Linux
python3 install.py install both
```

Команда `install desktop` применит только обои для дневного и ночного режимов GNOME и выберет розовый акцент, если эта версия GNOME поддерживает его. Для настройки нужны `gsettings` и доступ к сеансу пользователя. Команда `install codex` добавит только ярлык в меню приложений.

По умолчанию ярлык через `xdg-open` откроет в браузере локальную сцену с Крул, затем перейдёт в Codex Web. Esc пропускает сцену. При включённом в браузере сокращении движения показывается неподвижный кадр. Сам веб-чат сохраняет оформление сайта.

Для работы с локальными проектами установите Codex CLI и проверьте `codex --version` в обычном терминале. Следующая команда свяжет ярлык с CLI:

```sh
python3 install.py install codex --target cli
```

Ярлык откроет терминал с коротким титром и запустит CLI с подсветкой «Бархат». Чтобы открыть текущий каталог с той же подсветкой из своего терминала, используйте `codex -c 'tui.theme="krul-tepes"'`. Тема лежит в `$CODEX_HOME/themes/krul-tepes.tmTheme`, обычно это `~/.codex/themes/krul-tepes.tmTheme`. Чтобы вернуть браузерный вариант ярлыка, выберите `--target web`.

## Возврат

```sh
python3 install.py restore both
```

Подставьте `desktop` или `codex` вместо `both`, чтобы вернуть один компонент. Установщик запоминает цвета и обои перед первым применением. Если после установки вы сами выбрали другие обои или отредактировали ярлык, при возврате они сохранятся. Файлы комплекта и копия установщика для возврата остаются в `~/.local/share/sorvelune/releases/`, запись настроек в `~/.local/state/sorvelune/`. При заданных переменных XDG установщик использует соответствующие пользовательские каталоги.

## English

Download Sorvelune-Linux.tar.gz and SHA256SUMS.txt from the same release into one directory. Verify the checksum and look for `Sorvelune-Linux.tar.gz: OK` before extracting the archive. Python 3.8 or later is required. Run the installer from a terminal in your own graphical session. Use `python3 install.py install desktop` for the GNOME wallpaper and supported pink accent, or `python3 install.py install codex` for the launcher alone. GNOME requires GSettings. Other desktops can use the launcher with a freedesktop-compatible application menu.

The default launcher plays the portrait intro in your browser and opens Codex Web. It requires `xdg-open`. With Codex CLI on PATH, `python3 install.py install codex --target cli` opens a terminal with a short title and the Krul Tepes syntax theme. `NO_COLOR=1` skips the colored terminal title. Run `python3 install.py restore both` to restore your saved GNOME settings and remove the Sorvelune launcher and CLI theme. The installer preserves locally edited files.
