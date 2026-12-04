# Как собрать и выпустить Sorvelune

[Главная](../README.md) · [Запуски сборки](https://github.com/rtokin/Sorvelune/actions/workflows/packages.yml)

## Проверить перед выпуском

При отправке изменений в `main` GitHub Actions запускает **Build packages**. В Windows он собирает EXE для x64 и ARM64, сверяет контрольную сумму и проверяет пакет. В Linux распаковывает tar.gz и проверяет на отдельном профиле GSettings, что обои GNOME и ярлык Codex можно применить и вернуть по отдельности. В macOS распаковывает ZIP, компилирует ярлык, дожидается завершения заставки в WebKit и возвращает прежнее состояние.

В заданиях Linux и macOS сборка также сверяет портрет в расширении браузера с `design/art/chat-backdrop.jpg`. После распаковки архива и после установки она сравнивает содержимое всей папки расширения с результатом `scripts/build-web-backdrop.py`. При откате проверяет, что эта папка удалена.

Chromium открывает тестовую переписку и показывает, как расширение ведёт себя при смене страницы. Linux проверяет оконный фон с Xvfb, Openbox и picom. На Mac отдельный тест проверяет, как полупрозрачный портрет держится поверх края окна. Сборка также сверяет архитектуры Intel и Apple Silicon и проверяет подпись помощника. Для проверки внешнего вида на своих мониторах откройте Codex после установки и посмотрите на текст в обеих палитрах.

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

Архив для Linux можно собрать на любой из трёх систем с Python 3.9 или новее:

```sh
python3 scripts/build-linux.py --output-dir dist
```

Пакет для Mac включает оконный помощник для Apple Silicon и Intel. На Mac с Xcode Command Line Tools сборщик компилирует его из `app/macos/NativeBackdrop.swift`:

```sh
python3 scripts/build-macos.py --output dist/Sorvelune-macOS.zip
```

На Linux и Windows можно собрать macOS ZIP с уже готовым помощником. Возьмите `Sorvelune/native-backdrop/native-backdrop` из проверенного macOS-архива той же версии. После правок в Swift сначала пересоберите помощник на Mac. Следующая команда ожидает, что бинарник лежит в `.build/native-backdrop`:

```sh
python3 scripts/build-macos.py --native-backdrop .build/native-backdrop --output dist/Sorvelune-macOS.zip
```

В Windows для этих команд используйте `py -3` вместо `python3`. В папке `dist` появятся архивы с именами, которые использует страница загрузки.

## Выпустить версию

Проверьте, что сборка нужного коммита в `main` прошла. Выберите свободный номер версии в формате `vX.Y.Z`.

Если менялся настольный клиент OpenAI, запустите в Actions проверку **Desktop window compatibility** через **Run workflow**. Она скачивает действующие пакеты с сайта OpenAI и открывает их без входа в аккаунт. На Ubuntu проверяются прозрачность активного окна и её возврат, на Mac проверяется положение портрета относительно настоящего окна приложения.

```powershell
git switch main
git pull --ff-only origin main
$tag = Read-Host 'Введите тег нового релиза'
git tag $tag
if ($LASTEXITCODE -eq 0) { git push origin "refs/tags/$tag" }
```

До отправки тега можно записать, что изменилось для пользователей, в `docs/releases/vX.Y.Z.md` и включить файл в коммит релиза. GitHub Actions возьмёт текст из отмеченной версии и добавит его над списком загрузок. [Пример для v1.1.0](releases/v1.1.0.md)

Отправка тега запускает сборку того же коммита на трёх системах. После проверок GitHub Actions создаёт черновик, прикрепляет EXE, tar.gz, ZIP и два файла с контрольными суммами, затем публикует релиз. Только задача публикации получает разрешение на запись.

В `SHA256SUMS.txt` перечислены все три пакета. Файл `Sorvelune-Setup.sha256` также нужен командному установщику Windows. В Linux проверить скачанные файлы можно командой `sha256sum --ignore-missing -c SHA256SUMS.txt`. В macOS выполните `shasum -a 256 Sorvelune-macOS.zip` и сравните результат со строкой архива в `SHA256SUMS.txt`.

Если загрузка файлов прервалась, откройте неудавшийся запуск в **Actions** и нажмите **Re-run failed jobs**. Сборка использует загруженные артефакты и дополнит сохранившийся черновик. Для замены уже опубликованных файлов выпустите новый тег. [Релизы Sorvelune](https://github.com/rtokin/Sorvelune/releases) · [Команда создания релиза](https://cli.github.com/manual/gh_release_create)

В архивы включены портреты, обои и шрифт. Для публикации собственной версии условия на эти материалы и на исходный код указаны отдельно. [Материалы](../design/art/CREDITS.md) · [Лицензия на код](../LICENSE)
