# Krul Tepes РґР»СЏ Linux

РќР° GNOME РљСЂСѓР» РїРѕСЏРІР»СЏРµС‚СЃСЏ РЅР° СЂР°Р±РѕС‡РµРј СЃС‚РѕР»Рµ. РќР° РґСЂСѓРіРёС… РѕР±РѕР»РѕС‡РєР°С… РјРѕР¶РЅРѕ РїРѕСЃС‚Р°РІРёС‚СЊ С‚РѕР»СЊРєРѕ СЏСЂР»С‹Рє **Codex - Krul Tepes**. РЈСЃС‚Р°РЅРѕРІС‰РёРє СЂР°Р±РѕС‚Р°РµС‚ РІ РґРѕРјР°С€РЅРµР№ РїР°РїРєРµ. РћС‚РєСЂРѕР№С‚Рµ С‚РµСЂРјРёРЅР°Р» РѕС‚ СЃРІРѕРµРіРѕ РёРјРµРЅРё, Р±РµР· `sudo`. РќСѓР¶РЅС‹ Linux СЃ РіСЂР°С„РёС‡РµСЃРєРѕР№ СЃРµСЃСЃРёРµР№ Рё Python 3.8 РёР»Рё РЅРѕРІРµРµ.

## РЈСЃС‚Р°РЅРѕРІРєР°

РЎРєР°С‡Р°Р№С‚Рµ `Sorvelune-Linux.tar.gz` Рё `Sorvelune-Linux.sha256` РёР· РѕРґРЅРѕРіРѕ СЂРµР»РёР·Р°. Р’ РїР°РїРєРµ Р·Р°РіСЂСѓР·РєРё РІС‹РїРѕР»РЅРёС‚Рµ:

```sh
sha256sum --ignore-missing -c SHA256SUMS.txt
tar -xzf Sorvelune-Linux.tar.gz
cd Sorvelune-Linux
python3 install.py install both
```

РљРѕРјР°РЅРґР° `install desktop` РїСЂРёРјРµРЅРёС‚ С‚РѕР»СЊРєРѕ РѕР±РѕРё РґР»СЏ РґРЅРµРІРЅРѕРіРѕ Рё РЅРѕС‡РЅРѕРіРѕ СЂРµР¶РёРјРѕРІ GNOME Рё РІС‹Р±РµСЂРµС‚ СЂРѕР·РѕРІС‹Р№ Р°РєС†РµРЅС‚, РµСЃР»Рё СЌС‚Р° РІРµСЂСЃРёСЏ GNOME РїРѕРґРґРµСЂР¶РёРІР°РµС‚ РµРіРѕ. Р”Р»СЏ РЅР°СЃС‚СЂРѕР№РєРё РЅСѓР¶РЅС‹ `gsettings` Рё РґРѕСЃС‚СѓРї Рє СЃРµР°РЅСЃСѓ РїРѕР»СЊР·РѕРІР°С‚РµР»СЏ. РљРѕРјР°РЅРґР° `install codex` РґРѕР±Р°РІРёС‚ С‚РѕР»СЊРєРѕ СЏСЂР»С‹Рє РІ РјРµРЅСЋ РїСЂРёР»РѕР¶РµРЅРёР№.

РџРѕ СѓРјРѕР»С‡Р°РЅРёСЋ СЏСЂР»С‹Рє С‡РµСЂРµР· `xdg-open` РѕС‚РєСЂРѕРµС‚ РІ Р±СЂР°СѓР·РµСЂРµ Р»РѕРєР°Р»СЊРЅСѓСЋ СЃС†РµРЅСѓ СЃ РљСЂСѓР», Р·Р°С‚РµРј РїРµСЂРµР№РґС‘С‚ РІ Codex Web. Esc РїСЂРѕРїСѓСЃРєР°РµС‚ СЃС†РµРЅСѓ. РџСЂРё РІРєР»СЋС‡С‘РЅРЅРѕРј РІ Р±СЂР°СѓР·РµСЂРµ СЃРѕРєСЂР°С‰РµРЅРёРё РґРІРёР¶РµРЅРёСЏ РїРѕРєР°Р·С‹РІР°РµС‚СЃСЏ РЅРµРїРѕРґРІРёР¶РЅС‹Р№ РєР°РґСЂ. РЎР°Рј РІРµР±-С‡Р°С‚ СЃРѕС…СЂР°РЅСЏРµС‚ РѕС„РѕСЂРјР»РµРЅРёРµ СЃР°Р№С‚Р°.

Р”Р»СЏ СЂР°Р±РѕС‚С‹ СЃ Р»РѕРєР°Р»СЊРЅС‹РјРё РїСЂРѕРµРєС‚Р°РјРё СѓСЃС‚Р°РЅРѕРІРёС‚Рµ Codex CLI Рё РїСЂРѕРІРµСЂСЊС‚Рµ `codex --version` РІ РѕР±С‹С‡РЅРѕРј С‚РµСЂРјРёРЅР°Р»Рµ. РЎР»РµРґСѓСЋС‰Р°СЏ РєРѕРјР°РЅРґР° СЃРІСЏР¶РµС‚ СЏСЂР»С‹Рє СЃ CLI:

```sh
python3 install.py install codex --target cli
```

РЇСЂР»С‹Рє РѕС‚РєСЂРѕРµС‚ С‚РµСЂРјРёРЅР°Р» СЃ РєРѕСЂРѕС‚РєРёРј С‚РёС‚СЂРѕРј Рё Р·Р°РїСѓСЃС‚РёС‚ CLI СЃ РїРѕРґСЃРІРµС‚РєРѕР№ В«Р‘Р°СЂС…Р°С‚В». Р§С‚РѕР±С‹ РѕС‚РєСЂС‹С‚СЊ С‚РµРєСѓС‰РёР№ РєР°С‚Р°Р»РѕРі СЃ С‚РѕР№ Р¶Рµ РїРѕРґСЃРІРµС‚РєРѕР№ РёР· СЃРІРѕРµРіРѕ С‚РµСЂРјРёРЅР°Р»Р°, РёСЃРїРѕР»СЊР·СѓР№С‚Рµ `codex -c 'tui.theme="krul-tepes"'`. РўРµРјР° Р»РµР¶РёС‚ РІ `$CODEX_HOME/themes/krul-tepes.tmTheme`, РѕР±С‹С‡РЅРѕ СЌС‚Рѕ `~/.codex/themes/krul-tepes.tmTheme`. Р§С‚РѕР±С‹ РІРµСЂРЅСѓС‚СЊ Р±СЂР°СѓР·РµСЂРЅС‹Р№ РІР°СЂРёР°РЅС‚ СЏСЂР»С‹РєР°, РІС‹Р±РµСЂРёС‚Рµ `--target web`.

## Р’РѕР·РІСЂР°С‚

```sh
python3 install.py restore both
```

РџРѕРґСЃС‚Р°РІСЊС‚Рµ `desktop` РёР»Рё `codex` РІРјРµСЃС‚Рѕ `both`, С‡С‚РѕР±С‹ РІРµСЂРЅСѓС‚СЊ РѕРґРёРЅ РєРѕРјРїРѕРЅРµРЅС‚. РЈСЃС‚Р°РЅРѕРІС‰РёРє Р·Р°РїРѕРјРёРЅР°РµС‚ С†РІРµС‚Р° Рё РѕР±РѕРё РїРµСЂРµРґ РїРµСЂРІС‹Рј РїСЂРёРјРµРЅРµРЅРёРµРј. Р•СЃР»Рё РїРѕСЃР»Рµ СѓСЃС‚Р°РЅРѕРІРєРё РІС‹ СЃР°РјРё РІС‹Р±СЂР°Р»Рё РґСЂСѓРіРёРµ РѕР±РѕРё РёР»Рё РѕС‚СЂРµРґР°РєС‚РёСЂРѕРІР°Р»Рё СЏСЂР»С‹Рє, РїСЂРё РІРѕР·РІСЂР°С‚Рµ РѕРЅРё СЃРѕС…СЂР°РЅСЏС‚СЃСЏ. Р¤Р°Р№Р»С‹ РєРѕРјРїР»РµРєС‚Р° Рё РєРѕРїРёСЏ СѓСЃС‚Р°РЅРѕРІС‰РёРєР° РґР»СЏ РІРѕР·РІСЂР°С‚Р° РѕСЃС‚Р°СЋС‚СЃСЏ РІ `~/.local/share/sorvelune/releases/`, Р·Р°РїРёСЃСЊ РЅР°СЃС‚СЂРѕРµРє РІ `~/.local/state/sorvelune/`. РџСЂРё Р·Р°РґР°РЅРЅС‹С… РїРµСЂРµРјРµРЅРЅС‹С… XDG СѓСЃС‚Р°РЅРѕРІС‰РёРє РёСЃРїРѕР»СЊР·СѓРµС‚ СЃРѕРѕС‚РІРµС‚СЃС‚РІСѓСЋС‰РёРµ РїРѕР»СЊР·РѕРІР°С‚РµР»СЊСЃРєРёРµ РєР°С‚Р°Р»РѕРіРё.

## English

Download Sorvelune-Linux.tar.gz and SHA256SUMS.txt from the same release into one directory. Verify the checksum and look for `Sorvelune-Linux.tar.gz: OK` before extracting the archive. Python 3.8 or later is required. Run the installer from a terminal in your own graphical session. Use `python3 install.py install desktop` for the GNOME wallpaper and supported pink accent, or `python3 install.py install codex` for the launcher alone. GNOME requires GSettings. Other desktops can use the launcher with a freedesktop-compatible application menu.

The default launcher plays the portrait intro in your browser and opens Codex Web. It requires `xdg-open`. With Codex CLI on PATH, `python3 install.py install codex --target cli` opens a terminal with a short title and the Krul Tepes syntax theme. `NO_COLOR=1` skips the colored terminal title. Run `python3 install.py restore both` to restore your saved GNOME settings and remove the Sorvelune launcher and CLI theme. The installer preserves locally edited files.
