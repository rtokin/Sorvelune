# Krul Tepes для macOS

Распакуйте ZIP и откройте `Install.command`. В меню выберите ярлык Codex, обои или оба пункта. Установщик работает в вашей учётной записи. Пакет рассчитан на macOS 14 и новее. Для запуска клиента понадобится совместимый Mac с установленным официальным Codex.

В папке `~/Applications` появится **Codex - Krul Tepes.app**. Его можно перетащить в Dock. При открытии WebKit показывает заставку, затем macOS передаёт управление Codex. Клавиша Esc пропускает сцену. При включённом уменьшении движения в системных настройках остаётся короткий статичный кадр.

## Где появится портрет

**В приложении Codex для Mac.** В меню выберите «Добавить портрет в окно Codex для Mac» или выполните `./Install.command install portrait`. Откройте **Codex - Krul Tepes**. Справа поверх окна появится полупрозрачный портрет. Рисунок плавно исчезает к полю ввода и левому краю. При переключении в другое приложение или сворачивании окна он скрывается. В узких окнах (меньше 640 × 390 точек) портрет тоже скрыт. Это отдельный визуальный слой над окном, поэтому он может слегка окрасить и текст. Ввод и щелчки получает само приложение. Чтобы убрать только портрет, выполните `./Install.command restore portrait`.

**В Codex Web.** Выберите «Фон в Codex Web» либо выполните `./Install.command install web`. В Chrome откройте `chrome://extensions`, в Edge используйте `edge://extensions`. Включите режим разработчика, нажмите «Загрузить распакованное расширение» и выберите папку `~/Library/Application Support/Sorvelune/macOS/browser-backdrop`. В окне выбора папки удобно нажать ⌘⇧G и вставить путь. Обновите открытую страницу Codex. Под сообщениями в `chatgpt.com/codex` появится фон. Если задание открылось по адресу `chatgpt.com/c/…`, нажмите значок Sorvelune в меню расширений. Повторный щелчок убирает рисунок. Для полного удаления уберите расширение из браузера, выполните `./Install.command restore web` и обновите страницу.

**В локальном Codex CLI.** Для готового варианта нужны [kitty 0.36+](https://sw.kovidgoyal.net/kitty/) и установленный Codex CLI. Выберите «Фон в Codex CLI (kitty)» либо выполните `./Install.command install terminal`. В ваших «Программах» появится `Codex CLI - Krul Tepes.command`. Он открывает отдельное окно kitty с портретом за текстом терминала. Чтобы удалить ярлык и его файлы, выполните `./Install.command restore terminal`.

Если вы пользуетесь встроенным Terminal, после установки компонента `terminal` можно взять тот же рисунок. В Terminal откройте «Настройки» → «Профили», создайте копию тёмного профиля и дайте ей имя «Krul Tepes». На вкладке «Текст» в настройках фона выберите изображение `~/Library/Application Support/Sorvelune/macOS/terminal/chat-backdrop.jpg`. Откройте новое окно с этим профилем и выполните `codex`. Для возврата удалите созданный профиль в Terminal. [Настройка фона в Terminal](https://support.apple.com/guide/terminal/trmltxt/mac)

**Палитра.** Если на Mac есть Python 3.9+ и установленный Codex поддерживает настройку палитры, при установке обычного ярлыка применяется «Бархат». После штатного перезапуска клиента появятся новые цвета и шрифты. Команда `./Install.command install codex light` применит светлый вариант. Прежние пять параметров сохраняются для возврата. Для ручного импорта в меню установщика выберите «Скопировать палитру». «Бархат» содержит тёмные сливовые оттенки, «Бумага» использует тёплый светлый фон. В настройках внешнего вида Codex экспортируйте текущую палитру, откройте импорт соответствующего варианта и вставьте строку. В обеих темах текст набран Helvetica Neue, код набран Menlo.

**Обои.** Используйте эту функцию на рабочем пространстве со статичной фотографией. Чтобы изменить фон другого пространства, переключитесь на него и повторите установку обоев. Вернуть фон можно через то же меню в том же пространстве с подключёнными дисплеями.

**Возврат.** В меню есть отдельные пункты для Codex и рабочего стола. Скрипт полного возврата лежит в `~/Library/Application Support/Sorvelune/macOS/Restore.command`. Для отмены ручного импорта палитры используйте сохранённую тему в Codex.

## Terminal

```bash
./Install.command check
./Install.command install codex
./Install.command install desktop
./Install.command palette dark
./Install.command restore all
```

Команды запускают из распакованного каталога. Если Finder показывает предупреждение о разработчике, ознакомьтесь с [порядком открытия приложений на Mac](https://support.apple.com/en-us/102445). Установщик создаёт ярлык штатной утилитой macOS `osacompile`.

## English

Extract the ZIP and open **Install.command**. Choose the Codex launcher, static desktop wallpaper, or both. The launcher appears at `~/Applications/Codex - Krul Tepes.app`. Drag it to the Dock to open Codex with the Krul intro. Press Esc to skip. The launcher uses the copy of Codex already installed on your Mac.

**Codex for Mac.** Run `./Install.command install portrait`, then open **Codex - Krul Tepes**. A translucent portrait appears over the right side of the active window. It lets clicks through and disappears when you switch apps, minimize Codex or make the window smaller than 640 × 390 points. This is a separate overlay and can slightly tint the text. Run `./Install.command restore portrait` to remove it and keep the launcher.

**Codex Web.** Run `./Install.command install web`. Open the Extensions page in Chrome or Edge, enable Developer mode, click **Load unpacked** and select `~/Library/Application Support/Sorvelune/macOS/browser-backdrop`. In the folder picker, press ⇧⌘G to enter the path. Reload the Codex Web page. For a task opened at `chatgpt.com/c/…`, click the Sorvelune extension icon to toggle that conversation's backdrop. To remove it, remove Sorvelune from browser extensions, run `./Install.command restore web` and reload the tab.

**Codex CLI.** Install kitty 0.36+ and Codex CLI, then run `./Install.command install terminal`. Open **Codex CLI - Krul Tepes.command** in your user's Applications folder. That kitty window displays the artwork behind the terminal text. Run `./Install.command restore terminal` to remove it. In Apple's Terminal you can also duplicate a dark profile under Settings → Profiles, choose the installed `terminal/chat-backdrop.jpg` under Text → Background → Image and run `codex` in a new window with that profile. Delete the extra profile in Terminal when finished.

With Python 3.9+ and a compatible Codex client, installing the launcher selects Velvet and saves your previous theme settings. Quit and reopen Codex to reload the colors. Run `./Install.command install codex light` for Paper. For manual import, use **Copy the Velvet palette** for dark mode or **Copy the Paper palette** for light mode. Export your current colors from Codex before importing the clipboard text into the matching appearance card. The macOS version uses Helvetica Neue and Menlo.

Wallpaper applies to the current Space on displays with static pictures. Switch to each Space where you applied it to restore that wallpaper. Open the installer again to restore individual components, or run `~/Library/Application Support/Sorvelune/macOS/Restore.command`. To reverse a manual color import, import your saved palette in Codex.
