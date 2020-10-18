//
//  DotroomPreviewView.m
//  Dotroom
//
//  Created by Alex Lifa on 10/18/20.
//

#import "DotroomPreviewView.h"
#import "DotroomRenderer.h"

@implementation DotroomPreviewView {
    NSStackView *_emptyState;
}

- (instancetype)initWithDevice:(id<MTLDevice>)device renderer:(DotroomRenderer *)renderer {
    self = [super initWithFrame:NSZeroRect device:device];
    if (!self) {
        return nil;
    }

    self.delegate = renderer;
    self.paused = YES;
    self.enableSetNeedsDisplay = YES;
    self.colorPixelFormat = MTLPixelFormatBGRA8Unorm_sRGB;
    self.clearColor = MTLClearColorMake(0.022, 0.025, 0.032, 1.0);
    self.colorspace = NSColorSpace.sRGBColorSpace.CGColorSpace;
    [self setAccessibilityElement:YES];
    [self setAccessibilityRole:NSAccessibilityImageRole];
    [self setAccessibilityLabel:@"Image preview"];
    [self installEmptyState];
    return self;
}

- (void)installEmptyState {
    NSImageView *icon = [NSImageView imageViewWithImage:
        [NSImage imageWithSystemSymbolName:@"photo.on.rectangle.angled" accessibilityDescription:nil]];
    icon.symbolConfiguration = [NSImageSymbolConfiguration configurationWithPointSize:32
                                                                               weight:NSFontWeightLight];
    icon.contentTintColor = [NSColor colorWithWhite:0.65 alpha:1.0];

    NSTextField *label = [NSTextField labelWithString:@"Open a PNG or JPEG to begin"];
    label.font = [NSFont systemFontOfSize:14 weight:NSFontWeightMedium];
    label.textColor = [NSColor colorWithWhite:0.84 alpha:1.0];

    _emptyState = [NSStackView stackViewWithViews:@[icon, label]];
    _emptyState.orientation = NSUserInterfaceLayoutOrientationVertical;
    _emptyState.alignment = NSLayoutAttributeCenterX;
    _emptyState.spacing = 14;
    _emptyState.translatesAutoresizingMaskIntoConstraints = NO;
    [self addSubview:_emptyState];
    [NSLayoutConstraint activateConstraints:@[
        [_emptyState.centerXAnchor constraintEqualToAnchor:self.centerXAnchor],
        [_emptyState.centerYAnchor constraintEqualToAnchor:self.centerYAnchor]
    ]];
}

- (void)imageDidChange {
    _emptyState.hidden = YES;
    self.needsDisplay = YES;
}

@end
