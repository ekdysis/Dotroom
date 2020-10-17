//
//  DotroomWindowController.h
//  Dotroom
//
//  Created by Alex Lifa on 10/16/20.
//

#import <AppKit/AppKit.h>
#import <Metal/Metal.h>

NS_ASSUME_NONNULL_BEGIN

@interface DotroomWindowController : NSWindowController

- (nullable instancetype)initWithDevice:(id<MTLDevice>)device error:(NSError **)error;
- (IBAction)openImage:(nullable id)sender;

@end

NS_ASSUME_NONNULL_END
