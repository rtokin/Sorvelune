# Сборка и публикация

[К установке](../README.md)

## Собрать и проверить установщик

На Windows x64 или ARM64 установите SDK .NET 10. Сборке нужен доступ к NuGet и загрузчику WebView2 от Microsoft. В PowerShell из корня репозитория выполните:

```powershell
.\scripts\build-setup.ps1
.\scripts\install\install.cmd verify
if ($LASTEXITCODE -ne 0) { throw 'Проверка установщика завершилась ошибкой.' }
Get-FileHash .\Sorvelune-Setup.exe -Algorithm SHA256
```

В корне появятся `Sorvelune-Setup.exe` и `Sorvelune-Setup.sha256`. Первый содержит обе архитектуры, второй нужен для сверки загрузки. Команда `verify` сверяет контрольную сумму, проверяет содержимое пакета и подпись загрузчика WebView2. Тема при такой проверке не применяется.

## Подготовить GitHub

В проекте уже есть ветка `main`. Перед отправкой проверьте список файлов и настройки удалённого репозитория. EXE и данные восстановления в Git не входят. Исходники содержат четыре иллюстрации для темы. Условия их распространения разберите до публикации исходников и EXE. [Материалы и права](../design/art/CREDITS.md)

```powershell
git status --short --branch
git ls-files
git remote -v
```

После собственных правок создайте коммит. Используйте email GitHub noreply, если хотите скрыть свой основной адрес.

```powershell
git add -A
git diff --cached --check
git diff --cached --stat
git commit -m "Update Krul Tepes theme"
```

Чтобы создать новый закрытый репозиторий через GitHub CLI и отправить текущую ветку:

```powershell
gh auth login
gh repo create sorvelune --private --source . --remote origin
git push -u origin main
```

Если уже создали пустой репозиторий на сайте, подключите его вместо `gh repo create`:

```powershell
git remote add origin https://github.com/OWNER/REPO.git
git push -u origin main
```

## Выпустить установщик

Для первого релиза можно взять тег `v1.0.0`. Для следующего выпуска укажите новый номер. Выполните в папке, где лежат свежие EXE и SHA-256:

```powershell
git tag v1.0.0
git push origin v1.0.0
gh release create v1.0.0 .\Sorvelune-Setup.exe .\Sorvelune-Setup.sha256 --verify-tag --title "Sorvelune 1.0.0 · Krul Tepes" --notes "Krul Tepes for Windows and Codex"
```

Проверьте, что оба файла отображаются в **Releases** именно под этими именами. Командный установщик скачивает их из одного опубликованного релиза. В README и в примере запроса для Codex подставляйте ссылку на этот репозиторий. Для команды, скачивающей без входа в GitHub, репозиторий и релиз должны быть публичными. [Создание релиза через GitHub CLI](https://cli.github.com/manual/gh_release_create)
