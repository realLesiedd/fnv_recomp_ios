#include <stdint.h>
#import <UIKit/UIKit.h>
#import <Metal/Metal.h>
#import <QuartzCore/CAMetalLayer.h>

@interface FNVMetalView : UIView
- (BOOL)presentBGRA:(const uint32_t *)pixels
              width:(int)width
             height:(int)height
         pitchBytes:(int)pitchBytes;
@property(nonatomic, readonly) NSUInteger presentedFrameCount;
@end
