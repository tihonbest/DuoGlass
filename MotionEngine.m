#import "MotionEngine.h"
#import <math.h>

@interface DGMotionEngine ()
@property (nonatomic, strong) CMMotionManager *manager;
@property (nonatomic) CGFloat unwrappedRoll;
@property (nonatomic) CGFloat previousRoll;
@property (nonatomic) CGFloat displayAngle;
@property (nonatomic) BOOL hasPrevious;
@end

static CGFloat DGGWrapDegrees(CGFloat value) {
    value = fmod(value + 180.0, 360.0);
    if (value < 0) value += 360.0;
    return value - 180.0;
}

@implementation DGMotionEngine
- (instancetype)init {
    if ((self = [super init])) {
        _manager = [CMMotionManager new];
        _manager.deviceMotionUpdateInterval = 1.0 / 60.0;
    }
    return self;
}
- (BOOL)available { return self.manager.isDeviceMotionAvailable; }

- (void)start {
    if (!self.available || self.manager.deviceMotionActive) return;
    self.hasPrevious = NO;
    [self.manager startDeviceMotionUpdatesUsingReferenceFrame:CMAttitudeReferenceFrameXArbitraryZVertical
                                                       toQueue:[NSOperationQueue mainQueue]
                                                   withHandler:^(CMDeviceMotion *motion, NSError *error) {
        if (!motion || error) return;
        // The reference pose is screen-up. Gravity isolates roll from linear motion.
        const double gx = motion.gravity.x;
        const double gz = -motion.gravity.z;
        if (!isfinite(gx) || !isfinite(gz) || hypot(gx, gz) < 0.35) return;

        CGFloat roll = atan2(gx, gz) * 180.0 / M_PI;
        if (!self.hasPrevious) {
            self.previousRoll = roll;
            self.unwrappedRoll = roll;
            self.hasPrevious = YES;
            return;
        }

        self.unwrappedRoll += DGGWrapDegrees(roll - self.previousRoll);
        self.previousRoll = roll;
        CGFloat target = fmax(-180.0, fmin(180.0, -2.0 * self.unwrappedRoll));
        self.displayAngle += (target - self.displayAngle) * 0.24;
        if (fabs(target - self.displayAngle) < 0.04) self.displayAngle = target;
        if (self.angleHandler) self.angleHandler(self.displayAngle);
    }];
}
- (void)stop {
    [self.manager stopDeviceMotionUpdates];
    self.hasPrevious = NO;
}
- (void)recalibrate {
    self.hasPrevious = NO;
    self.unwrappedRoll = 0;
    self.previousRoll = 0;
    self.displayAngle = 0;
    if (self.angleHandler) self.angleHandler(0);
}
- (void)dealloc { [self stop]; }
@end
