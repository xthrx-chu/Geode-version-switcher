#import <Foundation/Foundation.h>

extern void GVSInstallStandaloneTweak(void);

@interface GVSStandaloneFrameworkLoader : NSObject
@end

@implementation GVSStandaloneFrameworkLoader

+ (void)load {
    GVSInstallStandaloneTweak();
}

@end
