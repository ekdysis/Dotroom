//
//  AppDelegate.m
//  Dotroom
//
//  Created by Alex Lifa on 10/15/20.
//

#import "AppDelegate.h"
#import "DotroomWindowController.h"

@implementation AppDelegate {
    DotroomWindowController *_windowController;
}

- (void)applicationDidFinishLaunching:(NSNotification *)notification {
    id<MTLDevice> device = MTLCreateSystemDefaultDevice();
    NSError *error = nil;
    if (device) {
        _windowController = [[DotroomWindowController alloc] initWithDevice:device error:&error];
    }

    if (!_windowController) {
        NSAlert *alert = [[NSAlert alloc] init];
        alert.messageText = @"Dotroom couldn’t start";
        alert.informativeText = error.localizedDescription ?: @"This Mac couldn’t provide a Metal device.";
        [alert runModal];
        [NSApp terminate:nil];
        return;
    }

    [self installMenu];
    [_windowController showWindow:nil];
    if (@available(macOS 14.0, *)) {
        [NSApp activate];
    } else {
        [NSApp activateIgnoringOtherApps:YES];
    }
}

- (BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication *)sender {
    return YES;
}

- (void)installMenu {
    NSMenu *menu = [[NSMenu alloc] init];
    NSMenuItem *appItem = [[NSMenuItem alloc] init];
    appItem.submenu = [[NSMenu alloc] initWithTitle:@"Dotroom"];
    [appItem.submenu addItemWithTitle:@"Quit Dotroom" action:@selector(terminate:) keyEquivalent:@"q"];
    [menu addItem:appItem];

    NSMenuItem *fileItem = [[NSMenuItem alloc] init];
    fileItem.submenu = [[NSMenu alloc] initWithTitle:@"File"];
    NSMenuItem *openItem = [fileItem.submenu addItemWithTitle:@"Open Image…"
                                                     action:@selector(openImage:)
                                              keyEquivalent:@"o"];
    openItem.target = _windowController;
    [fileItem.submenu addItemWithTitle:@"Close Window" action:@selector(performClose:) keyEquivalent:@"w"];
    [menu addItem:fileItem];
    NSApp.mainMenu = menu;
}

@end
