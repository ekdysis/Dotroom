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
    [self checkRenderedColorsForRenderer:renderer device:device];

    XCTAssertTrue([renderer loadImageAtURL:jpeg error:&error], @"%@", error);
    XCTAssertTrue(NSEqualSizes(renderer.imageSize, NSMakeSize(24, 40)));

    NSURL *invalid = [directory URLByAppendingPathComponent:@"unreadable.png"];
    XCTAssertTrue([@"This is not an image." writeToURL:invalid atomically:YES encoding:NSUTF8StringEncoding error:&error]);
    error = nil;
    XCTAssertFalse([renderer loadImageAtURL:invalid error:&error]);
    XCTAssertNotNil(error.localizedDescription);
    XCTAssertTrue(NSEqualSizes(renderer.imageSize, NSMakeSize(24, 40)));
}

- (void)checkRenderedColorsForRenderer:(DotroomRenderer *)renderer device:(id<MTLDevice>)device {
    MTLTextureDescriptor *output = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatBGRA8Unorm_sRGB
                                                                                     width:48
                                                                                    height:32
                                                                                 mipmapped:NO];
    output.usage = MTLTextureUsageRenderTarget;
    MTLRenderPassDescriptor *pass = [MTLRenderPassDescriptor renderPassDescriptor];
    pass.colorAttachments[0].texture = [device newTextureWithDescriptor:output];
    pass.colorAttachments[0].storeAction = MTLStoreActionStore;

    id<MTLCommandBuffer> commands = [renderer commandBufferForRenderPass:pass];
    XCTAssertNotNil(commands);
    if (!commands) {
        return;
    }

    id<MTLBuffer> pixel = [device newBufferWithLength:256 options:MTLResourceStorageModeShared];
    id<MTLBlitCommandEncoder> blit = [commands blitCommandEncoder];
    [blit copyFromTexture:pass.colorAttachments[0].texture
              sourceSlice:0
              sourceLevel:0
             sourceOrigin:MTLOriginMake(0, 0, 0)
               sourceSize:MTLSizeMake(1, 1, 1)
                 toBuffer:pixel
        destinationOffset:0
   destinationBytesPerRow:256
 destinationBytesPerImage:256];
    [blit endEncoding];
    [commands commit];
    [commands waitUntilCompleted];
    XCTAssertNil(commands.error);

    const unsigned char *bgra = pixel.contents;
    XCTAssertEqualWithAccuracy(bgra[0], 213, 1);
    XCTAssertEqualWithAccuracy(bgra[1], 101, 1);
    XCTAssertEqualWithAccuracy(bgra[2], 54, 1);
    XCTAssertEqual(bgra[3], 255);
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
