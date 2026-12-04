# Krul Tepes для macOS

Распакуйте ZIP и откройте `Install.command`. В меню выберите ярлык Codex, обои или оба пункта. Установщик работает в вашей учётной записи. Пакет рассчитан на macOS 14 и новее. Для запуска клиента понадобится совместимый Mac с установленным официальным Codex.

В папке `~/Applications` появится **Codex - Krul Tepes.app**. Его можно перетащить в Dock. При открытии WebKit показывает заставку, затем macOS передаёт управление Codex. Клавиша Esc пропускает сцену. При включённом уменьшении движения в системных настройках остаётся короткий статичный кадр.

**Палитра.** Если на Mac есть Python 3.9+ и установленный Codex поддерживает настройку палитры, при установке ярлыка применяется «Бархат». После штатного перезапуска клиента появятся новые цвета и шрифты. Команда `./Install.command install codex light` применит светлый вариант. Прежние пять параметров сохраняются для возврата. Для ручного импорта в меню установщика выберите «Скопировать палитру». «Бархат» содержит тёмные сливовые оттенки, «Бумага» использует тёплый светлый фон. В настройках внешнего вида Codex экспортируйте текущую палитру, откройте импорт соответствующего варианта и вставьте строку. В обеих темах текст набран Helvetica Neue, код набран Menlo. Портрет позади сообщений поддерживает версия Sorvelune для Windows.

**Обои.** Используйте эту функцию на рабочем пространстве со статичной фотографией. Чтобы изменить фон другого пространства, переключитесь на него и повторите установку обоев. Вернуть фон можно через то же меню в том же пространстве с подключёнными дисплеями.

**Возврат.** В меню есть отдельные пункты для Codex и рабочего стола. Скрипт полного возврата лежит в `~/Library/Application Support/Sorvelune/macOS/Restore.command`. Для отмены ручного импорта палитры используйте сохранённую тему в Codex.

## Terminal

```bash
./Install.command check
./Install.command install codex
./Install.command install desktop
./Install.command palette dark
./Install.command restore both
```

Команды запускают из распакованного каталога. Если Finder показывает предупреждение о разработчике, ознакомьтесь с [порядком открытия приложений на Mac](https://support.apple.com/en-us/102445). Установщик создаёт ярлык штатной утилитой macOS `osacompile`.

## English

Extract the ZIP and open **Install.command**. Choose the Codex launcher, static desktop wallpaper, or both. The launcher appears at `~/Applications/Codex - Krul Tepes.app`. Drag it to the Dock to open Codex with the Krul intro. Press Esc to skip. The launcher uses the copy of Codex already installed on your Mac.

With Python 3.9+ and a compatible Codex client, installing the launcher selects Velvet and saves your previous theme settings. Quit and reopen Codex to reload the colors. Run `./Install.command install codex light` for Paper. For manual import, use **Copy the Velvet palette** for dark mode or **Copy the Paper palette** for light mode. Export your current colors from Codex before importing the clipboard text into the matching appearance card. The macOS version uses Helvetica Neue and Menlo.

Wallpaper applies to the current Space on displays with static pictures. Switch to each Space where you applied it to restore that wallpaper. Open the installer again to restore individual components, or run `~/Library/Application Support/Sorvelune/macOS/Restore.command`. To reverse a manual color import, import your saved palette in Codex.
