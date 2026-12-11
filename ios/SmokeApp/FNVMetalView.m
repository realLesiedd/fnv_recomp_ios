#import "FNVMetalView.h"

extern void fnv_ios_platform_tap(void);

@implementation FNVMetalView {
    id<MTLDevice> _device;
    id<MTLCommandQueue> _queue;
    id<MTLTexture> _uploadTexture;
    NSUInteger _uploadWidth;
    NSUInteger _uploadHeight;
    NSUInteger _presentedFrameCount;
}

- (void)touchesBegan:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    (void)touches;
    (void)event;
    fnv_ios_platform_tap();
    [super touchesBegan:touches withEvent:event];
}

+ (Class)layerClass {
    return [CAMetalLayer class];
}

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (!self) return nil;

    _device = MTLCreateSystemDefaultDevice();
    if (!_device) return self;

    _queue = [_device newCommandQueue];
    CAMetalLayer *metalLayer = (CAMetalLayer *)self.layer;
    metalLayer.device = _device;
    metalLayer.pixelFormat = MTLPixelFormatBGRA8Unorm;
    metalLayer.framebufferOnly = NO;
    metalLayer.presentsWithTransaction = NO;
    metalLayer.contentsScale = UIScreen.mainScreen.scale;
    self.opaque = YES;
    self.backgroundColor = UIColor.blackColor;
    return self;
}

- (NSUInteger)presentedFrameCount {
    return _presentedFrameCount;
}

- (BOOL)presentBGRA:(const uint32_t *)pixels width:(int)width height:(int)height pitchBytes:(int)pitchBytes {
    if (!_device || !_queue || !pixels || width <= 0 || height <= 0 || pitchBytes < width * 4) return NO;

    CAMetalLayer *metalLayer = (CAMetalLayer *)self.layer;
    metalLayer.drawableSize = CGSizeMake(width, height);

    if (!_uploadTexture || _uploadWidth != (NSUInteger)width || _uploadHeight != (NSUInteger)height) {
        MTLTextureDescriptor *descriptor =
            [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatBGRA8Unorm
                                                               width:(NSUInteger)width
                                                              height:(NSUInteger)height
                                                           mipmapped:NO];
        descriptor.storageMode = MTLStorageModeShared;
        descriptor.usage = MTLTextureUsageShaderRead;
        _uploadTexture = [_device newTextureWithDescriptor:descriptor];
        _uploadWidth = (NSUInteger)width;
        _uploadHeight = (NSUInteger)height;
        if (!_uploadTexture) return NO;
    }

    MTLRegion region = MTLRegionMake2D(0, 0, (NSUInteger)width, (NSUInteger)height);
    [_uploadTexture replaceRegion:region mipmapLevel:0 withBytes:pixels bytesPerRow:(NSUInteger)pitchBytes];

    id<CAMetalDrawable> drawable = [metalLayer nextDrawable];
    if (!drawable) return NO;

    id<MTLCommandBuffer> commandBuffer = [_queue commandBuffer];
    if (!commandBuffer) return NO;

    id<MTLBlitCommandEncoder> blit = [commandBuffer blitCommandEncoder];
    if (!blit) return NO;
    [blit copyFromTexture:_uploadTexture
              sourceSlice:0
              sourceLevel:0
             sourceOrigin:MTLOriginMake(0, 0, 0)
               sourceSize:MTLSizeMake((NSUInteger)width, (NSUInteger)height, 1)
                toTexture:drawable.texture
         destinationSlice:0
         destinationLevel:0
        destinationOrigin:MTLOriginMake(0, 0, 0)];
    [blit endEncoding];

    [commandBuffer presentDrawable:drawable];
    [commandBuffer commit];
    [commandBuffer waitUntilCompleted];

    if (commandBuffer.status != MTLCommandBufferStatusCompleted || commandBuffer.error) return NO;
    _presentedFrameCount++;
    return YES;
}

@end
