// osascript -l JavaScript desktop.js install|restore base-directory [wallpaper.png]
ObjC.import('AppKit');

const files = $.NSFileManager.defaultManager;
const desktop = $.NSWorkspace.sharedWorkspace;

function isType(path, type) {
    if (!files.fileExistsAtPath(path)) return false;
    const attributes = files.attributesOfItemAtPathError(path, null);
    return ObjC.unwrap(attributes.objectForKey($.NSFileType)) === type;
}

function directory(path) {
    if (!files.fileExistsAtPath(path)) {
        if (!files.createDirectoryAtPathWithIntermediateDirectoriesAttributesError(path, false, null, null)) {
            throw new Error('Could not create ' + path);
        }
    }
    if (!isType(path, 'NSFileTypeDirectory')) throw new Error('Expected a local directory: ' + path);
}

function copyFile(from, to) {
    if (!files.copyItemAtPathToPathError(from, to, null)) throw new Error('Could not copy ' + from);
}

function supportedExtension(path) {
    const match = /\.(png|jpe?g|tiff?)$/i.exec(path || '');
    return match && match[1].toLowerCase();
}

function picture(path) {
    return path && supportedExtension(path) && isType(path, 'NSFileTypeRegular') &&
        files.isReadableFileAtPath(path);
}

function currentPath(screen) {
    const url = desktop.desktopImageURLForScreen(screen);
    return url.isFileURL ? ObjC.unwrap(url.path) : null;
}

function screens() {
    const active = $.NSScreen.screens;
    const result = [];
    for (let i = 0; i < active.count; i++) {
        const screen = active.objectAtIndex(i);
        result.push({screen: screen, path: currentPath(screen)});
    }
    if (!result.length) throw new Error('A signed-in desktop session is required.');
    return result;
}

function apply(screen, path) {
    const error = Ref();
    const url = $.NSURL.fileURLWithPath(path);
    const options = desktop.desktopImageOptionsForScreen(screen);
    if (!desktop.setDesktopImageURLForScreenOptionsError(url, screen, options, error)) {
        throw new Error('Could not change wallpaper: ' + ObjC.unwrap(error[0].localizedDescription));
    }
}

function ownSlot(root, path) {
    if (!path || !path.startsWith(root + '/')) return null;
    const relative = path.slice(root.length + 1);
    if (!/^[\da-f]{8}(-[\da-f]{4}){3}-[\da-f]{12}\/krul-desktop\.png$/i.test(relative)) return null;
    const slot = path.slice(0, path.lastIndexOf('/'));
    if (!isType(root, 'NSFileTypeDirectory') || !isType(slot, 'NSFileTypeDirectory')) {
        throw new Error('Wallpaper backup directory is unavailable.');
    }
    return slot;
}

function sourceOf(slot) {
    const record = slot + '/source.txt';
    if (!isType(record, 'NSFileTypeRegular')) throw new Error('Missing wallpaper backup record.');
    const path = ObjC.unwrap($.NSString.stringWithContentsOfFileEncodingError(record, $.NSUTF8StringEncoding, null));
    if (!path || !path.startsWith('/') || !supportedExtension(path)) throw new Error('Invalid wallpaper backup record.');
    const saved = slot + '/before.' + supportedExtension(path);
    if (!picture(saved)) throw new Error('Missing wallpaper backup image.');
    if (picture(path) && files.contentsEqualAtPathAndPath(path, saved)) return path;
    return saved;
}

function stagePicture(root, item, source) {
    // A separate path per desktop keeps restoration independent of monitor order and Spaces.
    const slot = root + '/' + ObjC.unwrap($.NSUUID.UUID.UUIDString);
    directory(slot);
    const saved = slot + '/before.' + supportedExtension(item.path);
    copyFile(item.path, saved);
    if (!files.contentsEqualAtPathAndPath(item.path, saved)) throw new Error('The previous wallpaper changed during backup.');
    if (!$(item.path).writeToFileAtomicallyEncodingError(slot + '/source.txt', true, $.NSUTF8StringEncoding, null)) {
        throw new Error('Could not save the previous wallpaper location.');
    }
    const target = slot + '/krul-desktop.png';
    copyFile(source, target);
    return {screen: item.screen, before: item.path, after: target};
}

function commit(changes) {
    const applied = [];
    try {
        for (const change of changes) {
            if (currentPath(change.screen) !== change.before) throw new Error('Desktop changed during setup. Try again.');
            apply(change.screen, change.after);
            applied.push(change);
        }
    } catch (failure) {
        const errors = [];
        for (const change of applied.reverse()) {
            try {
                if (currentPath(change.screen) === change.after) apply(change.screen, change.before);
            } catch (error) { errors.push(error.message); }
        }
        if (errors.length) throw new Error(failure.message + '\nRollback: ' + errors.join('\n'));
        throw failure;
    }
}

function run(argv) {
    const [action, base, source] = argv;
    if (!base || !base.startsWith('/') || !['install', 'restore'].includes(action)) {
        throw new Error('Expected install or restore and the Sorvelune data directory.');
    }
    const root = base + '/wallpaper-snapshots';
    if (action === 'restore' && !files.fileExistsAtPath(root)) return 'No saved wallpaper.';
    const active = screens();
    const changes = [];
    if (action === 'restore') {
        for (const item of active) {
            const slot = ownSlot(root, item.path);
            if (slot) changes.push({screen: item.screen, before: item.path, after: sourceOf(slot)});
        }
    } else {
        if (!picture(source) || supportedExtension(source) !== 'png') throw new Error('Missing theme wallpaper PNG.');
        for (const item of active) {
            if (!picture(item.path)) throw new Error('Desktop setup requires a readable static PNG, JPEG or TIFF on each active screen.');
        }
        directory(root);
        for (const item of active) {
            const slot = ownSlot(root, item.path);
            if (slot) {
                const original = sourceOf(slot);
                if (!files.contentsEqualAtPathAndPath(item.path, source)) {
                    // A revised theme still restores the original photo.
                    const change = stagePicture(root, {screen: item.screen, path: original}, source);
                    change.before = item.path;
                    changes.push(change);
                }
                continue;
            }
            changes.push(stagePicture(root, item, source));
        }
    }
    commit(changes);
    return 'Wallpapers changed on ' + changes.length + ' active screen(s).';
}
