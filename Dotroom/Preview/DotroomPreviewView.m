//
//  DotroomPreviewView.m
//  Dotroom
//
//  Created by Alex Lifa on 10/18/20.
//

#import "DotroomPreviewView.h"
#import "DotroomRenderer.h"

#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

@implementation DotroomPreviewView {
    DotroomRenderer *_renderer;
    NSStackView *_emptyState;
    BOOL _draggingDivider;
}

- (instancetype)initWithDevice:(id<MTLDevice>)device renderer:(DotroomRenderer *)renderer {
    self = [super initWithFrame:NSZeroRect device:device];
    if (!self) {
        return nil;
    }

    _renderer = renderer;
    self.delegate = renderer;
    self.paused = YES;
    self.enableSetNeedsDisplay = YES;
    self.colorPixelFormat = MTLPixelFormatBGRA8Unorm_sRGB;
    self.clearColor = MTLClearColorMake(0.022, 0.025, 0.032, 1.0);
    self.colorspace = NSColorSpace.sRGBColorSpace.CGColorSpace;
    [self setAccessibilityElement:YES];
    [self setAccessibilityRole:NSAccessibilityImageRole];
    [self setAccessibilityLabel:@"Image preview"];
    [self registerForDraggedTypes:@[NSPasteboardTypeFileURL]];
    [self installEmptyState];
    return self;
}

- (void)installEmptyState {
    NSImageView *icon = [NSImageView imageViewWithImage:
        [NSImage imageWithSystemSymbolName:@"photo.on.rectangle.angled" accessibilityDescription:nil]];
    icon.symbolConfiguration = [NSImageSymbolConfiguration configurationWithPointSize:32
                                                                               weight:NSFontWeightLight];
    icon.contentTintColor = [NSColor colorWithWhite:0.65 alpha:1.0];

    NSTextField *label = [NSTextField labelWithString:@"Drop a PNG or JPEG here"];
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
    [self.window invalidateCursorRectsForView:self];
    [self setAccessibilityLabel:@"Comparison divider"];
    [self setAccessibilityRole:NSAccessibilitySliderRole];
    [self setAccessibilityHelp:@"Move left or right to compare the original and dithered image."];
    self.toolTip = @"Drag or use the arrow keys to compare.";
    [self setAccessibilityMinValue:@0];
    [self setAccessibilityMaxValue:@100];
    [self updateDivider:0.5f];
}

- (BOOL)acceptsFirstResponder {
    return _emptyState.hidden;
}

- (void)resetCursorRects {
    NSRect rect = [DotroomRenderer imageRectForSize:_renderer.imageSize inBounds:self.bounds];
    if (!NSIsEmptyRect(rect)) {
        [self addCursorRect:rect cursor:NSCursor.resizeLeftRightCursor];
    }
}

- (void)mouseDown:(NSEvent *)event {
    NSRect imageRect = [DotroomRenderer imageRectForSize:_renderer.imageSize inBounds:self.bounds];
    NSPoint point = [self convertPoint:event.locationInWindow fromView:nil];
    _draggingDivider = NSPointInRect(point, imageRect);
    if (_draggingDivider) {
        [self.window makeFirstResponder:self];
        [self updateDivider:(point.x - NSMinX(imageRect)) / NSWidth(imageRect)];
    }
}

- (void)mouseDragged:(NSEvent *)event {
    if (_draggingDivider) {
        NSRect imageRect = [DotroomRenderer imageRectForSize:_renderer.imageSize inBounds:self.bounds];
        NSPoint point = [self convertPoint:event.locationInWindow fromView:nil];
        [self updateDivider:(point.x - NSMinX(imageRect)) / MAX(NSWidth(imageRect), 1.0)];
    }
}

- (void)mouseUp:(NSEvent *)event {
    _draggingDivider = NO;
}

- (void)keyDown:(NSEvent *)event {
    if (event.modifierFlags & (NSEventModifierFlagCommand | NSEventModifierFlagControl | NSEventModifierFlagOption)) {
        [super keyDown:event];
        return;
    }
    NSString *key = event.charactersIgnoringModifiers;
    if (key.length == 1) {
        switch ([key characterAtIndex:0]) {
            case NSLeftArrowFunctionKey:
                [self accessibilityPerformDecrement];
                return;
            case NSRightArrowFunctionKey:
                [self accessibilityPerformIncrement];
                return;
            default:
                break;
        }
    }
    [super keyDown:event];
}

- (BOOL)accessibilityPerformIncrement {
    [self updateDivider:_renderer.divider + 0.025f];
    return YES;
}

- (BOOL)accessibilityPerformDecrement {
    [self updateDivider:_renderer.divider - 0.025f];
    return YES;
}

- (void)updateDivider:(float)value {
    _renderer.divider = value;
    [self setAccessibilityValue:@(lroundf(_renderer.divider * 100.0f))];
    NSAccessibilityPostNotification(self, NSAccessibilityValueChangedNotification);
    self.needsDisplay = YES;
}

- (NSURL *)imageURLFromPasteboard:(NSPasteboard *)pasteboard {
    NSDictionary *options = @{
        NSPasteboardURLReadingFileURLsOnlyKey: @YES,
        NSPasteboardURLReadingContentsConformToTypesKey: @[UTTypePNG.identifier, UTTypeJPEG.identifier]
    };
    NSArray<NSURL *> *urls = [pasteboard readObjectsForClasses:@[NSURL.class] options:options];
    return urls.count == 1 ? urls.firstObject : nil;
}

- (NSDragOperation)draggingEntered:(id<NSDraggingInfo>)sender {
    if (self.openImage && (sender.draggingSourceOperationMask & NSDragOperationCopy) &&
        [self imageURLFromPasteboard:sender.draggingPasteboard]) {
        return NSDragOperationCopy;
    }
    return NSDragOperationNone;
}

- (BOOL)performDragOperation:(id<NSDraggingInfo>)sender {
    NSURL *url = [self imageURLFromPasteboard:sender.draggingPasteboard];
    return url && self.openImage && self.openImage(url);
}

@end
