# Как обновить страницу скачивания

Исходники страницы лежат в `site/` ветки `main`. GitHub Pages публикует собранный сайт из корня ветки `gh-pages`. Установщики хранятся в Releases. [Страница Sorvelune](https://rtokin.github.io/Sorvelune/) · [Релизы](https://github.com/rtokin/Sorvelune/releases)

## Собрать и посмотреть

Из корня проекта запустите в PowerShell:

```powershell
python site/build.py
if ($LASTEXITCODE) { throw 'Сборка страницы завершилась ошибкой' }
python -m http.server 8110 --bind 127.0.0.1 --directory .build/site
```

Откройте `http://127.0.0.1:8110/`, проверьте обе версии страницы и карточки загрузки. Остановить локальный сервер можно клавишами Ctrl+C.

Когда файлы уже опубликованы в Releases, пересоберите страницу с тегом, например `python site/build.py --release v1.0.0`. Сборщик проверит имена файлов и запишет прямые ссылки в HTML. Тогда установщики можно скачать и при отключённом JavaScript.

## Опубликовать

Убедитесь, что в `main` сохранены исходники той версии, которую хотите выпустить. Для ветки сайта возьмите отдельную рабочую копию. Так файлы страницы не смешаются с файлами программы.

```powershell
$pageSource = (Resolve-Path .build/site).Path
$checkout = Join-Path (Resolve-Path .build).Path ("pages-" + [guid]::NewGuid().ToString('N'))
git clone --branch gh-pages --single-branch https://github.com/rtokin/Sorvelune.git "$checkout"
if ($LASTEXITCODE) { throw 'Не удалось получить ветку gh-pages' }

Get-ChildItem -LiteralPath $pageSource -Force | Copy-Item -Destination $checkout -Recurse -Force -ErrorAction Stop
[IO.File]::WriteAllText((Join-Path $checkout '.nojekyll'), '')
git -C "$checkout" add --all
git -C "$checkout" diff --cached --stat
```

Сверьте список файлов. Если в сборке больше нет старого ресурса, удалите его в копии ветки сайта через `git rm`. Затем отправьте изменения:

```powershell
git -C "$checkout" commit -m "Update Sorvelune download page"
if ($LASTEXITCODE) { throw 'Коммит не создан. Проверьте git status' }
git -C "$checkout" push origin gh-pages
if ($LASTEXITCODE) { throw 'Проверьте доступ и состояние удалённой ветки' }
```

Для первой публикации в **Settings → Pages → Build and deployment** выберите **Deploy from a branch**, ветку **gh-pages** и каталог **/(root)**. Дальше достаточно обычного push в эту ветку. Результат сборки появится в **Actions → pages build and deployment**. [Настройка Pages](https://docs.github.com/en/pages/getting-started-with-github-pages/configuring-a-publishing-source-for-your-github-pages-site)
