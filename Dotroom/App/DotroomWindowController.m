//
//  DotroomWindowController.m
//  Dotroom
//
//  Created by Alex Lifa on 10/16/20.
//

#import "DotroomWindowController.h"
#import "DotroomPreviewView.h"
#import "DotroomRenderer.h"

#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

@implementation DotroomWindowController {
    DotroomRenderer *_renderer;
    DotroomPreviewView *_preview;
    NSTextField *_filename;
    NSSlider *_levels;
    NSSlider *_scale;
    NSTextField *_levelsValue;
    NSTextField *_scaleValue;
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

    _preview = [[DotroomPreviewView alloc] initWithDevice:device renderer:_renderer];
    _preview.translatesAutoresizingMaskIntoConstraints = NO;
    __weak typeof(self) weakSelf = self;
    _preview.openImage = ^BOOL(NSURL *url) {
        return [weakSelf loadImageAtURL:url];
    };

    NSVisualEffectView *sidebar = [[NSVisualEffectView alloc] init];
    sidebar.material = NSVisualEffectMaterialSidebar;
    sidebar.blendingMode = NSVisualEffectBlendingModeWithinWindow;
    sidebar.translatesAutoresizingMaskIntoConstraints = NO;
    [self installControlsInSidebar:sidebar];

    [content addSubview:openButton];
    [content addSubview:_filename];
    [content addSubview:separator];
    [content addSubview:_preview];
    [content addSubview:sidebar];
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
        [sidebar.topAnchor constraintEqualToAnchor:_preview.topAnchor],
        [sidebar.bottomAnchor constraintEqualToAnchor:content.bottomAnchor],
        [sidebar.leadingAnchor constraintEqualToAnchor:_preview.trailingAnchor],
        [sidebar.trailingAnchor constraintEqualToAnchor:content.trailingAnchor],
        [sidebar.widthAnchor constraintEqualToConstant:206]
    ]];
}

- (void)installControlsInSidebar:(NSView *)sidebar {
    _levels = [NSSlider sliderWithValue:_renderer.levelsPerChannel
                               minValue:2 maxValue:8 target:self action:@selector(controlsDidChange:)];
    _levels.numberOfTickMarks = 7;
    _levels.allowsTickMarkValuesOnly = YES;
    _levels.enabled = NO;

    _scale = [NSSlider sliderWithValue:_renderer.patternScale
                              minValue:1 maxValue:8 target:self action:@selector(controlsDidChange:)];
    _scale.numberOfTickMarks = 8;
    _scale.allowsTickMarkValuesOnly = YES;
    _scale.enabled = NO;

    _levelsValue = [NSTextField labelWithString:@""];
    _scaleValue = [NSTextField labelWithString:@""];
    NSView *levelsControl = [self controlWithTitle:@"Levels per Channel" slider:_levels value:_levelsValue];
    NSView *scaleControl = [self controlWithTitle:@"Pattern Scale" slider:_scale value:_scaleValue];

    NSStackView *controls = [NSStackView stackViewWithViews:@[levelsControl, scaleControl]];
    controls.orientation = NSUserInterfaceLayoutOrientationVertical;
    controls.alignment = NSLayoutAttributeWidth;
    controls.spacing = 23;
    controls.translatesAutoresizingMaskIntoConstraints = NO;
    [sidebar addSubview:controls];
    [NSLayoutConstraint activateConstraints:@[
        [controls.topAnchor constraintEqualToAnchor:sidebar.topAnchor constant:24],
        [controls.leadingAnchor constraintEqualToAnchor:sidebar.leadingAnchor constant:17],
        [controls.trailingAnchor constraintEqualToAnchor:sidebar.trailingAnchor constant:-17]
    ]];
    [self controlsDidChange:nil];
}

- (NSView *)controlWithTitle:(NSString *)title slider:(NSSlider *)slider value:(NSTextField *)value {
    NSTextField *label = [NSTextField labelWithString:title];
    label.font = [NSFont systemFontOfSize:[NSFont smallSystemFontSize] weight:NSFontWeightSemibold];
    label.translatesAutoresizingMaskIntoConstraints = NO;
    [slider setAccessibilityLabel:title];
    slider.translatesAutoresizingMaskIntoConstraints = NO;
    value.font = [NSFont monospacedDigitSystemFontOfSize:[NSFont smallSystemFontSize] weight:NSFontWeightRegular];
    value.textColor = NSColor.secondaryLabelColor;
    value.translatesAutoresizingMaskIntoConstraints = NO;

    NSView *row = [[NSView alloc] init];
    [row addSubview:label];
    [row addSubview:value];
    [row addSubview:slider];
    [NSLayoutConstraint activateConstraints:@[
        [label.topAnchor constraintEqualToAnchor:row.topAnchor],
        [label.leadingAnchor constraintEqualToAnchor:row.leadingAnchor],
        [value.centerYAnchor constraintEqualToAnchor:label.centerYAnchor],
        [value.trailingAnchor constraintEqualToAnchor:row.trailingAnchor],
        [label.trailingAnchor constraintLessThanOrEqualToAnchor:value.leadingAnchor constant:-8],
        [slider.topAnchor constraintEqualToAnchor:label.bottomAnchor constant:7],
        [slider.leadingAnchor constraintEqualToAnchor:row.leadingAnchor],
        [slider.trailingAnchor constraintEqualToAnchor:row.trailingAnchor],
        [slider.bottomAnchor constraintEqualToAnchor:row.bottomAnchor]
    ]];
    return row;
}

- (void)controlsDidChange:(id)sender {
    _renderer.levelsPerChannel = _levels.integerValue;
    _renderer.patternScale = _scale.integerValue;
    _levelsValue.integerValue = _levels.integerValue;
    _scaleValue.integerValue = _scale.integerValue;
    _preview.needsDisplay = YES;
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

- (BOOL)loadImageAtURL:(NSURL *)url {
    NSError *error = nil;
    if (![_renderer loadImageAtURL:url error:&error]) {
        NSAlert *alert = [[NSAlert alloc] init];
        alert.messageText = @"Couldn’t open the image";
        alert.informativeText = error.localizedDescription ?: @"Try a different PNG or JPEG.";
        [alert beginSheetModalForWindow:self.window completionHandler:nil];
        return NO;
    }

    _filename.stringValue = url.lastPathComponent;
    _filename.toolTip = url.lastPathComponent;
    _levels.enabled = YES;
    _scale.enabled = YES;
    [_preview imageDidChange];
    [self.window makeFirstResponder:_preview];
    return YES;
}

@end
