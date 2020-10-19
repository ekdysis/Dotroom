//
//  DotroomRenderer.m
//  Dotroom
//
//  Created by Alex Lifa on 10/17/20.
//

#import "DotroomRenderer.h"
#import "DotroomShaderUniforms.h"

#import <ImageIO/ImageIO.h>

static NSString *const DotroomErrorDomain = @"com.alexandralifa.Dotroom";
static const NSUInteger DotroomMaximumImageDimension = 4096;

@implementation DotroomRenderer {
    id<MTLCommandQueue> _commandQueue;
    id<MTLRenderPipelineState> _pipeline;
    MTKTextureLoader *_textureLoader;
    id<MTLTexture> _imageTexture;
}

- (instancetype)initWithDevice:(id<MTLDevice>)device error:(NSError **)error {
    self = [super init];
    if (!self) {
        return nil;
    }

    NSBundle *bundle = [NSBundle bundleForClass:[DotroomRenderer class]];
    id<MTLLibrary> library = [device newDefaultLibraryWithBundle:bundle error:error];
    if (!library) {
        return nil;
    }

    _commandQueue = [device newCommandQueue];
    MTLRenderPipelineDescriptor *descriptor = [[MTLRenderPipelineDescriptor alloc] init];
    descriptor.vertexFunction = [library newFunctionWithName:@"dotroomVertex"];
    descriptor.fragmentFunction = [library newFunctionWithName:@"dotroomFragment"];
    descriptor.colorAttachments[0].pixelFormat = MTLPixelFormatBGRA8Unorm_sRGB;
    if (!_commandQueue || !descriptor.vertexFunction || !descriptor.fragmentFunction) {
        if (error) {
            *error = [NSError errorWithDomain:DotroomErrorDomain code:1 userInfo:@{
                NSLocalizedDescriptionKey: @"The Metal shaders couldn’t be loaded."
            }];
        }
        return nil;
    }

    _pipeline = [device newRenderPipelineStateWithDescriptor:descriptor error:error];
    if (!_pipeline) {
        return nil;
    }

    _divider = 0.5f;
    _levelsPerChannel = 4;
    _patternScale = 2;
    _textureLoader = [[MTKTextureLoader alloc] initWithDevice:device];
    return self;
}

- (void)setDivider:(float)divider {
    _divider = fminf(1.0f, fmaxf(0.0f, divider));
}

- (NSSize)imageSize {
    return NSMakeSize(_imageTexture.width, _imageTexture.height);
}

- (CGImageRef)newPreviewImageAtURL:(NSURL *)url CF_RETURNS_RETAINED {
    CGImageSourceRef source = CGImageSourceCreateWithURL((__bridge CFURLRef)url, NULL);
    if (!source) {
        return NULL;
    }

    NSDictionary *options = @{
        (__bridge NSString *)kCGImageSourceCreateThumbnailFromImageAlways: @YES,
        (__bridge NSString *)kCGImageSourceCreateThumbnailWithTransform: @YES,
        (__bridge NSString *)kCGImageSourceThumbnailMaxPixelSize: @(DotroomMaximumImageDimension)
    };
    CGImageRef image = CGImageSourceCreateThumbnailAtIndex(source, 0, (__bridge CFDictionaryRef)options);
    CFRelease(source);
    if (!image) {
        return NULL;
    }

    /* ImageIO thumbnails can use a leading padding byte that MetalKit interprets as color. */
    size_t width = CGImageGetWidth(image);
    size_t height = CGImageGetHeight(image);
    CGBitmapInfo format = kCGBitmapByteOrder32Little | (CGBitmapInfo)kCGImageAlphaPremultipliedFirst;
    CGContextRef context = CGBitmapContextCreate(NULL, width, height, 8, 0,
                                                NSColorSpace.sRGBColorSpace.CGColorSpace, format);
    if (!context) {
        CGImageRelease(image);
        return NULL;
    }

    CGContextDrawImage(context, CGRectMake(0, 0, width, height), image);
    CGImageRelease(image);
    CGImageRef preview = CGBitmapContextCreateImage(context);
    CGContextRelease(context);
    return preview;
}

- (BOOL)loadImageAtURL:(NSURL *)url error:(NSError **)error {
    CGImageRef image = [self newPreviewImageAtURL:url];
    if (!image) {
        if (error) {
            *error = [NSError errorWithDomain:DotroomErrorDomain code:2 userInfo:@{
                NSLocalizedDescriptionKey: @"The file couldn’t be read as an image. Try a PNG or JPEG."
            }];
        }
        return NO;
    }

    id<MTLTexture> texture = [_textureLoader newTextureWithCGImage:image options:@{
        MTKTextureLoaderOptionSRGB: @YES,
        MTKTextureLoaderOptionOrigin: MTKTextureLoaderOriginTopLeft,
        MTKTextureLoaderOptionTextureUsage: @(MTLTextureUsageShaderRead | MTLTextureUsagePixelFormatView)
    } error:error];
    CGImageRelease(image);

    /* Some MetalKit versions return the sRGB bytes in a linear texture. */
    if (texture.pixelFormat == MTLPixelFormatBGRA8Unorm) {
        texture = [texture newTextureViewWithPixelFormat:MTLPixelFormatBGRA8Unorm_sRGB];
    } else if (texture.pixelFormat == MTLPixelFormatRGBA8Unorm) {
        texture = [texture newTextureViewWithPixelFormat:MTLPixelFormatRGBA8Unorm_sRGB];
    }
    if (!texture) {
        return NO;
    }

    _imageTexture = texture;
    return YES;
}

+ (NSRect)imageRectForSize:(NSSize)imageSize inBounds:(NSRect)bounds {
    if (imageSize.width <= 0 || imageSize.height <= 0 || NSIsEmptyRect(bounds)) {
        return NSZeroRect;
    }

    CGFloat scale = MIN(NSWidth(bounds) / imageSize.width, NSHeight(bounds) / imageSize.height);
    NSSize fitted = NSMakeSize(imageSize.width * scale, imageSize.height * scale);
    return NSMakeRect(NSMidX(bounds) - fitted.width / 2, NSMidY(bounds) - fitted.height / 2,
                      fitted.width, fitted.height);
}

- (void)mtkView:(MTKView *)view drawableSizeWillChange:(CGSize)size {
    view.needsDisplay = YES;
}

- (void)drawInMTKView:(MTKView *)view {
    MTLRenderPassDescriptor *pass = view.currentRenderPassDescriptor;
    id<CAMetalDrawable> drawable = view.currentDrawable;
    if (!pass || !drawable) {
        return;
    }

    CGFloat scale = view.drawableSize.width / MAX(NSWidth(view.bounds), 1.0);
    id<MTLCommandBuffer> commandBuffer = [self commandBufferForRenderPass:pass backingScale:scale];
    [commandBuffer presentDrawable:drawable];
    [commandBuffer commit];
}

- (id<MTLCommandBuffer>)commandBufferForRenderPass:(MTLRenderPassDescriptor *)pass
                                      backingScale:(CGFloat)scale {
    id<MTLTexture> target = pass.colorAttachments[0].texture;
    if (!target) {
        return nil;
    }

    id<MTLCommandBuffer> commandBuffer = [_commandQueue commandBuffer];
    id<MTLRenderCommandEncoder> encoder = [commandBuffer renderCommandEncoderWithDescriptor:pass];
    if (!encoder) {
        return nil;
    }

    if (_imageTexture) {
        NSSize size = NSMakeSize(target.width, target.height);
        NSRect rect = [DotroomRenderer imageRectForSize:self.imageSize
                                             inBounds:NSMakeRect(0, 0, size.width, size.height)];
        DotroomShaderUniforms uniforms = {
            .imageX = NSMinX(rect),
            .imageY = NSMinY(rect),
            .imageWidth = NSWidth(rect),
            .imageHeight = NSHeight(rect),
            .divider = self.divider,
            .levels = MAX(self.levelsPerChannel, 2),
            .patternScale = MAX(self.patternScale, 1),
            .backingScale = MAX(scale, 1.0)
        };
        [encoder setRenderPipelineState:_pipeline];
        [encoder setFragmentTexture:_imageTexture atIndex:0];
        [encoder setFragmentBytes:&uniforms length:sizeof(uniforms) atIndex:0];
        [encoder drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
    }

    [encoder endEncoding];
    return commandBuffer;
}

@end
