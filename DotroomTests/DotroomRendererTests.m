//
//  DotroomRendererTests.m
//  Dotroom
//
//  Created by Alex Lifa on 10/17/20.
//

#import <XCTest/XCTest.h>
#import "DotroomRenderer.h"

@interface DotroomRendererTests : XCTestCase
@end

@implementation DotroomRendererTests

- (void)testLandscapeAndPortraitImagesFitWithoutStretching {
    NSRect bounds = NSMakeRect(10, 20, 400, 300);
    NSRect landscape = [DotroomRenderer imageRectForSize:NSMakeSize(800, 400) inBounds:bounds];
    XCTAssertTrue(NSEqualRects(landscape, NSMakeRect(10, 70, 400, 200)));

    NSRect portrait = [DotroomRenderer imageRectForSize:NSMakeSize(100, 300) inBounds:bounds];
    XCTAssertTrue(NSEqualRects(portrait, NSMakeRect(160, 20, 100, 300)));
}

- (void)testFitReturnsEmptyRectForMissingImageOrViewport {
    XCTAssertTrue(NSIsEmptyRect([DotroomRenderer imageRectForSize:NSZeroSize
                                                         inBounds:NSMakeRect(0, 0, 400, 300)]));
    XCTAssertTrue(NSIsEmptyRect([DotroomRenderer imageRectForSize:NSMakeSize(400, 300)
                                                         inBounds:NSZeroRect]));
}

- (void)testRendererLoadsPNGAndJPEGAndPreservesImageOnFailure {
    id<MTLDevice> device = MTLCreateSystemDefaultDevice();
    XCTSkipIf(device == nil, @"The image-loading test requires a Metal device.");

    NSError *error = nil;
    DotroomRenderer *renderer = [[DotroomRenderer alloc] initWithDevice:device error:&error];
    XCTAssertNotNil(renderer, @"%@", error);
    if (!renderer) {
        return;
    }

    NSFileManager *files = NSFileManager.defaultManager;
    NSURL *directory = [files.temporaryDirectory URLByAppendingPathComponent:NSUUID.UUID.UUIDString isDirectory:YES];
    BOOL created = [files createDirectoryAtURL:directory withIntermediateDirectories:NO attributes:nil error:&error];
    XCTAssertTrue(created, @"%@", error);
    if (!created) {
        return;
    }
    [self addTeardownBlock:^{
        [files removeItemAtURL:directory error:nil];
    }];

    NSURL *png = [directory URLByAppendingPathComponent:@"image.png"];
    NSURL *jpeg = [directory URLByAppendingPathComponent:@"image.jpg"];
    XCTAssertTrue([[self imageDataWithWidth:48 height:32 fileType:NSBitmapImageFileTypePNG] writeToURL:png atomically:YES]);
    XCTAssertTrue([[self imageDataWithWidth:24 height:40 fileType:NSBitmapImageFileTypeJPEG] writeToURL:jpeg atomically:YES]);

    XCTAssertTrue([renderer loadImageAtURL:png error:&error], @"%@", error);
    XCTAssertTrue(NSEqualSizes(renderer.imageSize, NSMakeSize(48, 32)));
    renderer.divider = 1.0f;
    NSData *pixels = [self renderedRowForRenderer:renderer device:device backingScale:1];
    if (pixels) {
        const unsigned char *bgra = pixels.bytes;
        XCTAssertEqualWithAccuracy(bgra[0], 213, 1);
        XCTAssertEqualWithAccuracy(bgra[1], 101, 1);
        XCTAssertEqualWithAccuracy(bgra[2], 54, 1);
        XCTAssertEqual(bgra[3], 255);
    }

    XCTAssertTrue([renderer loadImageAtURL:jpeg error:&error], @"%@", error);
    XCTAssertTrue(NSEqualSizes(renderer.imageSize, NSMakeSize(24, 40)));

    NSURL *invalid = [directory URLByAppendingPathComponent:@"unreadable.png"];
    XCTAssertTrue([@"This is not an image." writeToURL:invalid atomically:YES encoding:NSUTF8StringEncoding error:&error]);
    error = nil;
    XCTAssertFalse([renderer loadImageAtURL:invalid error:&error]);
    XCTAssertNotNil(error.localizedDescription);
    XCTAssertTrue(NSEqualSizes(renderer.imageSize, NSMakeSize(24, 40)));
}

- (void)testDitheringRespondsToLevelsAndPatternScale {
    id<MTLDevice> device = MTLCreateSystemDefaultDevice();
    XCTSkipIf(device == nil, @"Dithering requires a Metal device.");

    DotroomRenderer *renderer = [self rendererWithTestImageOnDevice:device];
    if (!renderer) {
        return;
    }

    renderer.divider = 0.0f;
    renderer.levelsPerChannel = 4;
    renderer.patternScale = 1;
    NSData *fine = [self renderedRowForRenderer:renderer device:device backingScale:1];
    renderer.patternScale = 2;
    NSData *coarse = [self renderedRowForRenderer:renderer device:device backingScale:1];
    renderer.patternScale = 1;
    NSData *retina = [self renderedRowForRenderer:renderer device:device backingScale:2];
    renderer.levelsPerChannel = 2;
    NSData *binary = [self renderedRowForRenderer:renderer device:device backingScale:1];
    if (!fine || !coarse || !retina || !binary) {
        return;
    }

    const unsigned char *bgra = fine.bytes;
    XCTAssertEqualWithAccuracy(bgra[0], 170, 1);
    XCTAssertEqualWithAccuracy(bgra[1], 85, 1);
    XCTAssertEqualWithAccuracy(bgra[2], 0, 1);
    XCTAssertEqual(bgra[3], 255);

    /* The next two mid-gray pixels fall in neighboring cells at unit scale. */
    const unsigned char *largeCells = coarse.bytes;
    const unsigned char *twoLevels = binary.bytes;
    XCTAssertEqualWithAccuracy(bgra[4], 170, 1);
    XCTAssertEqualWithAccuracy(bgra[8], 85, 1);
    XCTAssertEqualWithAccuracy(largeCells[4], 85, 1);
    XCTAssertEqualWithAccuracy(largeCells[8], 170, 1);
    XCTAssertEqualObjects(coarse, retina);
    XCTAssertEqual(twoLevels[4], 255);
    XCTAssertEqual(twoLevels[8], 0);
}

- (void)testDividerShowsOriginalAndDitheredPixelsAndClampsAtEdges {
    id<MTLDevice> device = MTLCreateSystemDefaultDevice();
    XCTSkipIf(device == nil, @"Comparison requires a Metal device.");
    DotroomRenderer *renderer = [self rendererWithTestImageOnDevice:device];
    if (!renderer) {
        return;
    }

    XCTAssertEqualWithAccuracy(renderer.divider, 0.5f, 0.001f);
    renderer.patternScale = 1;
    renderer.levelsPerChannel = 2;
    NSData *split = [self renderedRowForRenderer:renderer device:device backingScale:1];
    renderer.divider = -0.2f;
    XCTAssertEqual(renderer.divider, 0.0f);
    NSData *dithered = [self renderedRowForRenderer:renderer device:device backingScale:1];
    renderer.divider = 1.2f;
    XCTAssertEqual(renderer.divider, 1.0f);
    NSData *original = [self renderedRowForRenderer:renderer device:device backingScale:1];
    if (!split || !dithered || !original) {
        return;
    }

    const unsigned char *comparison = split.bytes;
    const unsigned char *before = original.bytes;
    const unsigned char *after = dithered.bytes;
    XCTAssertEqualWithAccuracy(comparison[4 * 8], 128, 1);
    XCTAssertEqual(comparison[4 * 36], 0);
    XCTAssertEqual(after[4 * 8], 0);
    XCTAssertEqualWithAccuracy(before[4 * 36], 128, 1);
    XCTAssertEqual(after[0], 0);
    XCTAssertEqualWithAccuracy(before[4 * 47], 128, 1);
}

- (DotroomRenderer *)rendererWithTestImageOnDevice:(id<MTLDevice>)device {
    NSError *error = nil;
    DotroomRenderer *renderer = [[DotroomRenderer alloc] initWithDevice:device error:&error];
    XCTAssertNotNil(renderer, @"%@", error);
    if (!renderer) {
        return nil;
    }

    NSString *name = [NSUUID.UUID.UUIDString stringByAppendingPathExtension:@"png"];
    NSURL *png = [NSFileManager.defaultManager.temporaryDirectory URLByAppendingPathComponent:name];
    [self addTeardownBlock:^{
        [NSFileManager.defaultManager removeItemAtURL:png error:nil];
    }];
    NSData *image = [self imageDataWithWidth:48 height:32 fileType:NSBitmapImageFileTypePNG];
    XCTAssertTrue([image writeToURL:png atomically:YES]);
    XCTAssertTrue([renderer loadImageAtURL:png error:&error], @"%@", error);

    return renderer;
}

- (NSData *)renderedRowForRenderer:(DotroomRenderer *)renderer
                            device:(id<MTLDevice>)device
                      backingScale:(CGFloat)scale {
    MTLTextureDescriptor *output = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatBGRA8Unorm_sRGB
                                                                                     width:48
                                                                                    height:32
                                                                                 mipmapped:NO];
    output.usage = MTLTextureUsageRenderTarget;
    MTLRenderPassDescriptor *pass = [MTLRenderPassDescriptor renderPassDescriptor];
    pass.colorAttachments[0].texture = [device newTextureWithDescriptor:output];
    pass.colorAttachments[0].storeAction = MTLStoreActionStore;

    id<MTLCommandBuffer> commands = [renderer commandBufferForRenderPass:pass backingScale:scale];
    XCTAssertNotNil(commands);
    if (!commands) {
        return nil;
    }

    id<MTLBuffer> row = [device newBufferWithLength:256 options:MTLResourceStorageModeShared];
    id<MTLBlitCommandEncoder> blit = [commands blitCommandEncoder];
    [blit copyFromTexture:pass.colorAttachments[0].texture
              sourceSlice:0
              sourceLevel:0
             sourceOrigin:MTLOriginMake(0, 0, 0)
               sourceSize:MTLSizeMake(output.width, 1, 1)
                 toBuffer:row
        destinationOffset:0
   destinationBytesPerRow:256
 destinationBytesPerImage:256];
    [blit endEncoding];
    [commands commit];
    [commands waitUntilCompleted];
    XCTAssertNil(commands.error);

    return [NSData dataWithBytes:row.contents length:output.width * 4];
}

- (NSData *)imageDataWithWidth:(NSInteger)width height:(NSInteger)height fileType:(NSBitmapImageFileType)type {
    NSBitmapImageRep *image = [[NSBitmapImageRep alloc] initWithBitmapDataPlanes:NULL
                                                                     pixelsWide:width
                                                                     pixelsHigh:height
                                                                  bitsPerSample:8
                                                                samplesPerPixel:3
                                                                       hasAlpha:NO
                                                                       isPlanar:NO
                                                                 colorSpaceName:NSDeviceRGBColorSpace
                                                                   bytesPerRow:0
                                                                  bitsPerPixel:0];
    memset(image.bitmapData, 128, (size_t)image.bytesPerRow * (size_t)height);
    /* Distinct RGB values expose channel swaps and accidental double sRGB encoding. */
    image.bitmapData[0] = 54;
    image.bitmapData[1] = 101;
    image.bitmapData[2] = 213;
    image = [image bitmapImageRepByRetaggingWithColorSpace:NSColorSpace.sRGBColorSpace];
    return [image representationUsingType:type properties:@{}];
}

@end
