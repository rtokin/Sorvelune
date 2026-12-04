# Make a theme from a photograph

[Русский](authoring.ru.md) · [Back to the project](../README.md)

Pick a photograph with a clear subject. The intro can use a close crop, the desktop needs room around the edges, and chat needs a quiet area behind the text. A single picture can supply all four assets.

## A request you can give Codex

Open a separate working copy of Sorvelune. Replace the file path and choose the system where you want to use the result.

> Make a personal Sorvelune theme from the photograph at [path] for [Windows, macOS or Linux with the name of the desktop environment]. Call it “After Sunset”. Use the dusk sky as the surface colour and the lit window as the accent. Leave a quiet area behind messages. Start with a monochrome crop, dissolve into colour and keep Esc to skip. Show me the intro, both palettes and the wallpaper in a local preview. Keep the original outside this project. Wait for my request before installing or publishing this edition.

If the photograph must stay on the computer, provide its local path and request local crop and colour tools with a preview you can inspect yourself. Attaching the photograph to a chat or sending it to a cloud editor transfers the image to that service. The finished intro and installer contain extractable copies of the edited pictures.

## Tools for the job

GIMP or ImageMagick can handle crops and tonal adjustments. A connected image-generation tool can extend a clipped portrait if you are comfortable sending a copy to it. The Figma plugin is useful when your starting point is a Figma design with colour swatches and layout measurements. A photograph alone needs no Figma project.

**Find Skills** searches the skills catalogue. Use **color-motion** when a highlight or gradient fights the text, and **animation-principles** when a transition feels rushed or sluggish. If the skills already appear in Codex, invoke them by name. With Node.js and `npx` installed, these commands install missing skills for your Codex user:

```sh
npx skills add vercel-labs/skills --skill find-skills --agent codex --global
npx skills find color-motion
npx skills find animation-principles
npx skills add iart-ai/motion-design-skills --skill color-motion animation-principles --agent codex --global
```

Use `npx.cmd` in Windows PowerShell if execution policy blocks the PowerShell shim. To inspect the available names, run `npx skills add iart-ai/motion-design-skills --list`. Read the selected `SKILL.md` and any scripts it asks you to run. Open a new Codex session after installation. [Find Skills](https://github.com/vercel-labs/skills/tree/main/skills/find-skills) · [Motion design skills](https://github.com/iart-ai/motion-design-skills)

## Prepare the four images

For a first pass, run the local photo script from the repository root. Supply a JPEG, PNG or WebP file and choose a new output directory. The numbers `0.53 0.38` put the focus 53% across and 38% down the image as seen after applying the camera orientation.

```sh
python -m pip install Pillow
python scripts/prepare-photo.py "/path/to/photo.jpg" --output .build/my-art --focus 0.53 0.38
```

On macOS and Linux, Python may be installed as `python3`. Install Pillow in a virtual environment if the system manages its own Python packages. Open all four exports before copying them into `design/art/` in your personal checkout. The script drops EXIF on export. If editing by hand, apply the camera orientation first and export sRGB copies with EXIF and GPS metadata disabled.

| File under `design/art/` | What belongs there |
| --- | --- |
| `opening-ink.jpg` | A monochrome close-up with detail in the shadows and a clear point of focus. |
| `main-scene.jpg` | The colour shot. Keep the eyes or focal object steady as one frame reveals the next. Adjust the anchor points in `layout()` in `design/intro/animation.js`. |
| `desktop-wallpaper.png` | A 16:9 desktop picture. Leave space for icons and try a centre crop to see what a second monitor might cut off. |
| `chat-backdrop.jpg` | The conversation portrait on all three platforms. Keep the centre quiet and put the face on the right. The Windows installer also uses this image in its header. |

Change the title and caption in `design/intro/index.html`, and the English caption in `design/intro/animation.js`. For the Codex colours, start with `design/codex/velvet-dark.txt` and `paper-light.txt`. Keep the `codex-theme-v1:` prefix before the JSON. Set `surface` for the background, `ink` for text and `accent` for highlights. The added and removed line colours belong in `semanticColors`. Pick installed typefaces for `fonts.ui`, `fonts.content` and `fonts.code` on your target system.

To preview the source theme, run the following in PowerShell from the project root. Open `design/intro/index.html` and `design/codex/theme-gallery.html` in a browser.

```powershell
./scripts/prepare-intro.ps1
./scripts/prepare-theme-card.ps1
```

Compare `index.html?frame=250` with `index.html?frame=2920`. Turn on reduced motion and revisit the intro without a query string. Read a paragraph and a code block over the brightest and darkest parts of both palettes. Aim for a contrast ratio of at least 4.5:1 for ordinary text. Try the design in a narrow window and at full size. If you package for several systems, record which ones you actually opened on a desktop. [How to measure contrast](https://www.w3.org/WAI/WCAG22/Understanding/contrast-minimum.html)

## Keep your own technique in a skill

If you find yourself correcting the same framing error, ask **Skill Creator** to capture your correction. A repository-scoped skill can live in `.agents/skills/portrait-theme/SKILL.md`. For example:

> Use $skill-creator to create portrait-theme in .agents/skills/portrait-theme. Use it when I ask for a Sorvelune portrait theme. Preserve the eye line between shots, darken the reading area and test both palettes. If this skill already exists, update it and preserve the other instructions I wrote. Check the description and demonstrate it with a test photograph.

Start `SKILL.md` with the YAML fields `name` and `description`. Describe the technique and what you look for in the result. The `quick_validate.py` script bundled with Skill Creator can check the structure. To test behaviour, try a different photograph, such as a vertical portrait, and inspect where the eyes land in both frames. Keep personal paths and photographs outside the skill.
