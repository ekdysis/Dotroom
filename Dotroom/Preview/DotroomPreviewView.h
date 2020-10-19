//
//  DotroomPreviewView.h
//  Dotroom
//
//  Created by Alex Lifa on 10/18/20.
//

#import <MetalKit/MetalKit.h>

@class DotroomRenderer;

NS_ASSUME_NONNULL_BEGIN

@interface DotroomPreviewView : MTKView

@property (nonatomic, copy, nullable) BOOL (^openImage)(NSURL *url);

- (instancetype)initWithDevice:(id<MTLDevice>)device renderer:(DotroomRenderer *)renderer;
- (void)imageDidChange;

@end

NS_ASSUME_NONNULL_END
