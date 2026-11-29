# Коммит и публикация Sorvelune

[Главная](../README.md)

В локальной папке Sorvelune уже есть Git-репозиторий, ветка `main` и первый коммит. Начните с проверки:

```powershell
Set-Location "$env:USERPROFILE\Desktop\Sorvelune"
git status --short
git ls-files
git log -1 --format='%h %an %ae'
```

Если вы изменили исходники после первого коммита:

```powershell
git add -A
git diff --cached --check
git diff --cached --stat
git -c user.name="ВАШЕ ИМЯ" -c user.email="ВАШ АДРЕС GITHUB NOREPLY" commit -m "Update Sorvelune"
```

Со служебным адресом GitHub noreply личный email не попадёт в историю коммитов. Адрес можно скопировать со страницы Email в настройках GitHub.

### Создать закрытый репозиторий и отправить main

С установленным GitHub CLI:

```powershell
gh auth login
gh repo create sorvelune --private --source . --remote origin
git push -u origin main
```

Если репозиторий уже создан на сайте, укажите вместо этого его HTTPS-адрес:

```powershell
git remote add origin https://github.com/ВАШ_ЛОГИН/sorvelune.git
git push -u origin main
```

При создании через сайт оставьте репозиторий пустым, без начального README. Это позволит отправить существующий первый коммит без объединения историй. Для последующих обновлений после коммита достаточно `git push`. Готовый EXE при желании можно прикрепить к релизу GitHub. Установщик, тестовые сборки и папки восстановления исключены из Git.
