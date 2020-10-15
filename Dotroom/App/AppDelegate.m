//
//  AppDelegate.m
//  Dotroom
//
//  Created by Alex Lifa on 10/15/20.
//

#import "AppDelegate.h"

@implementation AppDelegate {
    NSWindowController *_windowController;
}

- (void)applicationDidFinishLaunching:(NSNotification *)notification {
    NSWindowStyleMask style = NSWindowStyleMaskTitled | NSWindowStyleMaskClosable |
                              NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable;
    NSWindow *window = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, 940, 590)
                                                   styleMask:style
                                                     backing:NSBackingStoreBuffered
                                                       defer:NO];
    window.title = @"Dotroom";
    window.contentMinSize = NSMakeSize(650, 390);
    [window center];

    [self installMenu];
    _windowController = [[NSWindowController alloc] initWithWindow:window];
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
    [fileItem.submenu addItemWithTitle:@"Close Window" action:@selector(performClose:) keyEquivalent:@"w"];
    [menu addItem:fileItem];
    NSApp.mainMenu = menu;
}

@end
