# Как собрать и выпустить Sorvelune

[Главная](../README.md) · [Запуски сборки](https://github.com/rtokin/Sorvelune/actions/workflows/packages.yml)

## Проверить перед выпуском

При отправке изменений в `main` GitHub Actions запускает **Build packages**. В Windows он собирает EXE для x64 и ARM64, сверяет контрольную сумму и проверяет пакет. В Linux распаковывает tar.gz и проверяет на отдельном профиле GSettings, что обои GNOME и ярлык Codex можно применить и вернуть по отдельности. В macOS распаковывает ZIP, компилирует ярлык, дожидается завершения заставки в WebKit и возвращает прежнее состояние. Кадрирование на разных мониторах и читаемость чата стоит проверить глазами на рабочем столе нужной системы.

Чтобы повторить проверку своей ветки, откройте **Actions → Build packages → Run workflow** и выберите ветку. Её также можно запустить через GitHub CLI:

```powershell
gh workflow run packages.yml --repo rtokin/Sorvelune --ref main
```

Готовые сборки появляются в разделе **Artifacts** выбранного запуска. ZIP из этого раздела служит контейнером GitHub Actions. Установщик или архив для пользователя лежит внутри.

## Собрать на своём компьютере

Из корня проекта в Windows выполните команды ниже. Потребуются SDK .NET 10 и интернет для NuGet и подписанного загрузчика WebView2 от Microsoft.

```powershell
.\scripts\build-setup.ps1
.\scripts\install\install.cmd verify
```

Рядом с README появятся `Sorvelune-Setup.exe` и `Sorvelune-Setup.sha256`. Проверка читает пакет и оставляет оформление рабочего стола в покое.

Для сборки двух других архивов нужен Python 3.9 или новее. В Linux и macOS выполните:

```sh
python3 scripts/build-linux.py --output-dir dist
python3 scripts/build-macos.py --output dist/Sorvelune-macOS.zip
```

В Windows для этих же команд используйте `py -3` вместо `python3`. В папке `dist` появятся архивы с именами, которые использует страница загрузки.

## Выпустить версию

Проверьте, что сборка нужного коммита в `main` прошла. Для примера ниже взят тег `v1.0.0`. Для следующего релиза укажите свободный номер в формате `vX.Y.Z`.

```powershell
git switch main
git pull --ff-only origin main
git tag v1.0.0
git push origin v1.0.0
```

Отправка тега запускает сборку того же коммита на трёх системах. После проверок GitHub Actions создаёт черновик, прикрепляет EXE, tar.gz, ZIP и два файла с контрольными суммами, затем публикует релиз. Только задача публикации получает разрешение на запись.

В `SHA256SUMS.txt` перечислены все три пакета. Файл `Sorvelune-Setup.sha256` также нужен командному установщику Windows. В Linux проверить скачанные файлы можно командой `sha256sum --ignore-missing -c SHA256SUMS.txt`. В macOS выполните `shasum -a 256 Sorvelune-macOS.zip` и сравните результат со строкой архива в `SHA256SUMS.txt`.

Если загрузка файлов прервалась, откройте неудавшийся запуск в **Actions** и нажмите **Re-run failed jobs**. Сборка использует загруженные артефакты и дополнит сохранившийся черновик. Для замены уже опубликованных файлов выпустите новый тег. [Релизы Sorvelune](https://github.com/rtokin/Sorvelune/releases) · [Команда создания релиза](https://cli.github.com/manual/gh_release_create)

В архивы включены портреты, обои и шрифт. Для публикации собственной версии условия на эти материалы и на исходный код указаны отдельно. [Материалы](../design/art/CREDITS.md) · [Лицензия на код](../LICENSE)
