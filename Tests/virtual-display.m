// Gives a test machine a second monitor for as long as this runs, so the live tests can run on GitHub.
// Uses private CoreGraphics classes, which is fine here: it's never part of the app.
#import <AppKit/AppKit.h>

@interface CGVirtualDisplayDescriptor : NSObject
@property (strong) dispatch_queue_t queue;
@property (strong) NSString *name;
@property unsigned int maxPixelsWide, maxPixelsHigh, productID, vendorID, serialNum;
@property CGSize sizeInMillimeters;
@end
@interface CGVirtualDisplayMode : NSObject
- (instancetype)initWithWidth:(unsigned int)width height:(unsigned int)height refreshRate:(double)rate;
@end
@interface CGVirtualDisplaySettings : NSObject
@property unsigned int hiDPI;
@property (strong) NSArray *modes;
@end
@interface CGVirtualDisplay : NSObject
@property (readonly) CGDirectDisplayID displayID;
- (instancetype)initWithDescriptor:(CGVirtualDisplayDescriptor *)descriptor;
- (BOOL)applySettings:(CGVirtualDisplaySettings *)settings;
@end

int main(void) {
    @autoreleasepool {
        CGVirtualDisplayDescriptor *descriptor = [NSClassFromString(@"CGVirtualDisplayDescriptor") new];
        descriptor.queue = dispatch_get_main_queue();
        descriptor.name = @"Decamp Test Display";
        descriptor.maxPixelsWide = 1920;
        descriptor.maxPixelsHigh = 1080;
        descriptor.sizeInMillimeters = CGSizeMake(597, 336);
        descriptor.productID = 0x1234;
        descriptor.vendorID = 0x3456;
        descriptor.serialNum = 1;
        CGVirtualDisplay *display = [[NSClassFromString(@"CGVirtualDisplay") alloc] initWithDescriptor:descriptor];
        CGVirtualDisplaySettings *settings = [NSClassFromString(@"CGVirtualDisplaySettings") new];
        settings.modes = @[[[NSClassFromString(@"CGVirtualDisplayMode") alloc] initWithWidth:1920 height:1080 refreshRate:60]];
        if (!display || ![display applySettings:settings]) { fprintf(stderr, "No virtual display\n"); return 1; }
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 2 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
            for (NSScreen *screen in NSScreen.screens)
                printf("%s %s\n", screen.localizedName.UTF8String, NSStringFromRect(screen.frame).UTF8String);
            fflush(stdout);
        });
        [NSApplication sharedApplication];
        [NSApp run];
        (void)display;
    }
}
