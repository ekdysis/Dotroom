//
//  DotroomWindowController.m
//  Dotroom
//
//  Created by Alex Lifa on 10/16/20.
//

#import "DotroomWindowController.h"
#import "DotroomRenderer.h"

#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

@implementation DotroomWindowController {
    DotroomRenderer *_renderer;
    MTKView *_preview;
    NSTextField *_filename;
}

- (instancetype)initWithDevice:(id<MTLDevice>)device error:(NSError **)error {
    DotroomRenderer *renderer = [[DotroomRenderer alloc] initWithDevice:device error:error];
    if (!renderer) {
        return nil;
    }

    NSWindowStyleMask style = NSWindowStyleMaskTitled | NSWindowStyleMaskClosable |
                              NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable;
    NSWindow *window = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, 940, 590)
                                                   styleMask:style
                                                     backing:NSBackingStoreBuffered
                                                       defer:NO];
    self = [super initWithWindow:window];
    if (!self) {
        return nil;
    }

    _renderer = renderer;
    window.title = @"Dotroom";
    window.contentMinSize = NSMakeSize(650, 390);
    [window center];
    [self installContentForDevice:device];
    return self;
}

- (void)installContentForDevice:(id<MTLDevice>)device {
    NSView *content = [[NSView alloc] init];
    self.window.contentView = content;

    NSButton *openButton = [NSButton buttonWithTitle:@"Open Image…" target:self action:@selector(openImage:)];
    openButton.bezelStyle = NSBezelStyleRounded;
    openButton.translatesAutoresizingMaskIntoConstraints = NO;
    [openButton setContentHuggingPriority:NSLayoutPriorityRequired forOrientation:NSLayoutConstraintOrientationHorizontal];

    _filename = [NSTextField labelWithString:@""];
    _filename.lineBreakMode = NSLineBreakByTruncatingMiddle;
    _filename.textColor = NSColor.secondaryLabelColor;
    _filename.translatesAutoresizingMaskIntoConstraints = NO;

    NSBox *separator = [[NSBox alloc] init];
    separator.boxType = NSBoxSeparator;
    separator.translatesAutoresizingMaskIntoConstraints = NO;

    _preview = [[MTKView alloc] initWithFrame:NSZeroRect device:device];
    _preview.colorPixelFormat = MTLPixelFormatBGRA8Unorm_sRGB;
    _preview.colorspace = NSColorSpace.sRGBColorSpace.CGColorSpace;
    _preview.clearColor = MTLClearColorMake(0.022, 0.025, 0.032, 1.0);
    _preview.paused = YES;
    _preview.enableSetNeedsDisplay = YES;
    _preview.delegate = _renderer;
    _preview.translatesAutoresizingMaskIntoConstraints = NO;
    [_preview setAccessibilityElement:YES];
    [_preview setAccessibilityRole:NSAccessibilityImageRole];
    [_preview setAccessibilityLabel:@"Image preview"];

    [content addSubview:openButton];
    [content addSubview:_filename];
    [content addSubview:separator];
    [content addSubview:_preview];
    [NSLayoutConstraint activateConstraints:@[
        [openButton.leadingAnchor constraintEqualToAnchor:content.leadingAnchor constant:15],
        [openButton.topAnchor constraintEqualToAnchor:content.topAnchor constant:11],
        [_filename.leadingAnchor constraintEqualToAnchor:openButton.trailingAnchor constant:14],
        [_filename.centerYAnchor constraintEqualToAnchor:openButton.centerYAnchor],
        [_filename.trailingAnchor constraintLessThanOrEqualToAnchor:content.trailingAnchor constant:-15],
        [separator.topAnchor constraintEqualToAnchor:openButton.bottomAnchor constant:11],
        [separator.leadingAnchor constraintEqualToAnchor:content.leadingAnchor],
        [separator.trailingAnchor constraintEqualToAnchor:content.trailingAnchor],
        [_preview.topAnchor constraintEqualToAnchor:separator.bottomAnchor],
        [_preview.leadingAnchor constraintEqualToAnchor:content.leadingAnchor],
        [_preview.bottomAnchor constraintEqualToAnchor:content.bottomAnchor],
        [_preview.trailingAnchor constraintEqualToAnchor:content.trailingAnchor]
    ]];
}

- (IBAction)openImage:(id)sender {
    NSOpenPanel *panel = [NSOpenPanel openPanel];
    panel.allowedContentTypes = @[UTTypePNG, UTTypeJPEG];
    panel.allowsMultipleSelection = NO;
    panel.canChooseDirectories = NO;
    __weak typeof(self) weakSelf = self;
    [panel beginSheetModalForWindow:self.window completionHandler:^(NSModalResponse response) {
        if (response == NSModalResponseOK && panel.URL) {
            [weakSelf loadImageAtURL:panel.URL];
        }
    }];
}

- (void)loadImageAtURL:(NSURL *)url {
    NSError *error = nil;
    if (![_renderer loadImageAtURL:url error:&error]) {
        NSAlert *alert = [[NSAlert alloc] init];
        alert.messageText = @"Couldn’t open the image";
        alert.informativeText = error.localizedDescription ?: @"Try a different PNG or JPEG.";
        [alert beginSheetModalForWindow:self.window completionHandler:nil];
        return;
    }

    _filename.stringValue = url.lastPathComponent;
    _filename.toolTip = url.lastPathComponent;
    _preview.needsDisplay = YES;
    [_preview setAccessibilityLabel:url.lastPathComponent];
}

@end
