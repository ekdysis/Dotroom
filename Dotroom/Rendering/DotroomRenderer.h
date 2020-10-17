//
//  DotroomRenderer.h
//  Dotroom
//
//  Created by Alex Lifa on 10/17/20.
//

#import <MetalKit/MetalKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface DotroomRenderer : NSObject <MTKViewDelegate>

@property (nonatomic, readonly) NSSize imageSize;

- (nullable instancetype)initWithDevice:(id<MTLDevice>)device error:(NSError **)error;
- (BOOL)loadImageAtURL:(NSURL *)url error:(NSError **)error;
- (nullable id<MTLCommandBuffer>)commandBufferForRenderPass:(MTLRenderPassDescriptor *)pass;
+ (NSRect)imageRectForSize:(NSSize)imageSize inBounds:(NSRect)bounds;

@end

NS_ASSUME_NONNULL_END
