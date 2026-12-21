#import <Foundation/Foundation.h>
#import <CoreMotion/CoreMotion.h>
NS_ASSUME_NONNULL_BEGIN
@interface DGMotionEngine : NSObject
@property (nonatomic, copy, nullable) void (^angleHandler)(CGFloat angleDegrees);
@property (nonatomic, readonly) BOOL available;
- (void)start;
- (void)stop;
- (void)recalibrate;
@end
NS_ASSUME_NONNULL_END
