#import <UIKit/UIKit.h>
#import <MetalKit/MetalKit.h>
NS_ASSUME_NONNULL_BEGIN
@interface DGFoldRenderer : NSObject <MTKViewDelegate>
@property (nonatomic, readonly) MTKView *view;
@property (nonatomic) CGFloat angleDegrees;
@property (nonatomic, readonly, nullable) id<MTLTexture> texture;
- (nullable instancetype)initWithFrame:(CGRect)frame;
- (void)updateSnapshot:(UIImage *)image;
@end
NS_ASSUME_NONNULL_END
