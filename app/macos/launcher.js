ObjC.import('AppKit');
ObjC.import('WebKit');

function showIntro(folder) {
    const app = $.NSApplication.sharedApplication;
    const screen = $.NSScreen.mainScreen.visibleFrame.size;
    const width = Math.min(1152, Math.floor(screen.width * 0.84), Math.floor(screen.height * 0.84 * 16 / 9));
    const bounds = $.NSMakeRect(0, 0, width, Math.round(width * 9 / 16));
    const style = $.NSWindowStyleMaskTitled | $.NSWindowStyleMaskClosable;
    const window = $.NSWindow.alloc.initWithContentRectStyleMaskBackingDefer(bounds, style, $.NSBackingStoreBuffered, false);
    window.title = 'Krul Tepes';
    window.releasedWhenClosed = false;
    window.backgroundColor = $.NSColor.colorWithSRGBRedGreenBlueAlpha(0.13, 0.11, 0.15, 1);
    const config = $.WKWebViewConfiguration.alloc.init;
    config.websiteDataStore = $.WKWebsiteDataStore.nonPersistentDataStore;
    const web = $.WKWebView.alloc.initWithFrameConfiguration(bounds, config);
    window.contentView = web;
    web.loadFileURLAllowingReadAccessToURL(folder.URLByAppendingPathComponent('index.html'), folder);
    window.center;
    window.makeKeyAndOrderFront(null);
    app.activateIgnoringOtherApps(true);
    const deadline = Date.now() + 12000;
    try {
        while (window.isVisible && Date.now() < deadline) {
            const event = app.nextEventMatchingMaskUntilDateInModeDequeue(
                0xffffffff, $.NSDate.dateWithTimeIntervalSinceNow(0.05), $.NSDefaultRunLoopMode, true);
            if (!event.isNil()) {
                if (event.type === $.NSEventTypeKeyDown && event.keyCode === 53) break;
                app.sendEvent(event);
            }
            app.updateWindows;
            const title = ObjC.unwrap(web.title);
            if (title === 'sorvelune-complete') return true;
            if (title === 'sorvelune-skipped' || title === 'sorvelune-assetError') break;
        }
    } finally {
        window.orderOut(null);
        window.close;
    }
    return false;
}

function startPortrait(verify) {
    const base = ObjC.unwrap($.NSHomeDirectory()) + '/Library/Application Support/Sorvelune/macOS/';
    const root = base + 'native-backdrop/';
    const files = $.NSFileManager.defaultManager;
    if (!files.fileExistsAtPath(base + '.native-backdrop.sha256') || !files.isExecutableFileAtPath(root + 'native-backdrop')) {
        if (verify) throw Error('Install the portrait component first.');
        return;
    }
    const portrait = $.NSTask.alloc.init;
    portrait.launchPath = root + 'native-backdrop';
    const photo = root + 'chat-backdrop.jpg';
    portrait.arguments = verify ? ['--verify', photo] : [photo];
    portrait.launch;
    if (verify) {
        portrait.waitUntilExit;
        if (portrait.terminationStatus !== 0) throw Error('Portrait verification failed.');
    }
}

function run(argv) {
    if (argv && argv[0] === 'verify-portrait') {
        startPortrait(true);
        return 'Rendered the portrait through the installed launcher helper.';
    }
    if (argv && argv[0] === 'verify-intro') {
        const app = $.NSApplication.sharedApplication;
        app.setActivationPolicy($.NSApplicationActivationPolicyAccessory);
        app.finishLaunching;
        if (!showIntro($.NSURL.fileURLWithPathIsDirectory(argv[1], true))) {
            throw Error('WebKit did not render the complete intro.');
        }
        return 'Rendered Krul Tepes in WKWebView.';
    }
    const workspace = $.NSWorkspace.sharedWorkspace;
    const client = workspace.URLForApplicationWithBundleIdentifier('com.openai.codex');
    if (client.isNil()) {
        const host = Application.currentApplication();
        host.includeStandardAdditions = true;
        const russian = ObjC.unwrap($.NSLocale.preferredLanguages.firstObject).startsWith('ru');
        host.displayAlert('Sorvelune', {message: russian ?
            'Установите Codex для macOS, затем откройте этот ярлык ещё раз.' :
            'Install Codex for macOS, then open this launcher again.'});
        return;
    }
    try { showIntro($.NSBundle.mainBundle.resourceURL.URLByAppendingPathComponent('intro')); }
    catch (error) { console.log('Sorvelune intro: ' + error.message); }
    if (!workspace.openURL(client)) throw Error('macOS could not open Codex.');
    startPortrait(false);
}
