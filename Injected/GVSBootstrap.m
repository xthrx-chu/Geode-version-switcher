#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import "GVSCore-Swift.h"

static char GVSButtonTargetKey;
static IMP GVSOriginalViewDidLoad;

@interface GVSInjectedButtonTarget : NSObject
@property(nonatomic, weak) UIViewController *host;
- (void)openVersions:(id)sender;
@end

@implementation GVSInjectedButtonTarget
- (void)openVersions:(id)sender {
    if (self.host) {
        [GVSInjectedEntry presentFrom:self.host];
    }
}
@end

static void GVSViewDidLoad(id self, SEL command) {
    if (GVSOriginalViewDidLoad) {
        ((void (*)(id, SEL))GVSOriginalViewDidLoad)(self, command);
    }
    if (![NSBundle.mainBundle.bundleIdentifier isEqualToString:@"com.geode.launcher"]) {
        return;
    }
    dispatch_async(dispatch_get_main_queue(), ^{
        UIViewController *host = (UIViewController *)self;
        if (objc_getAssociatedObject(host, &GVSButtonTargetKey)) {
            return;
        }
        UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
        button.translatesAutoresizingMaskIntoConstraints = NO;
        button.accessibilityIdentifier = @"com.xthrx.gvs.launcher-button";
        button.backgroundColor = UIColor.secondarySystemBackgroundColor;
        button.layer.cornerRadius = 12.0;
        button.layer.borderWidth = 1.0;
        button.layer.borderColor = UIColor.separatorColor.CGColor;
        button.titleLabel.font = [UIFont preferredFontForTextStyle:UIFontTextStyleSubheadline];
        [button setTitle:@"GD Versions" forState:UIControlStateNormal];
        [button setTitleColor:UIColor.labelColor forState:UIControlStateNormal];
        GVSInjectedButtonTarget *target = [GVSInjectedButtonTarget new];
        target.host = host;
        [button addTarget:target action:@selector(openVersions:) forControlEvents:UIControlEventTouchUpInside];
        [host.view addSubview:button];
        [NSLayoutConstraint activateConstraints:@[
            [button.leadingAnchor constraintEqualToAnchor:host.view.safeAreaLayoutGuide.leadingAnchor constant:16.0],
            [button.topAnchor constraintEqualToAnchor:host.view.safeAreaLayoutGuide.topAnchor constant:12.0],
            [button.heightAnchor constraintEqualToConstant:42.0],
            [button.widthAnchor constraintGreaterThanOrEqualToConstant:112.0]
        ]];
        objc_setAssociatedObject(host, &GVSButtonTargetKey, target, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    });
}

static void GVSInstallLauncherHook(void) {
    Class rootClass = NSClassFromString(@"RootViewController");
    if (!rootClass) {
        return;
    }
    Method method = class_getInstanceMethod(rootClass, @selector(viewDidLoad));
    if (!method || method_getImplementation(method) == (IMP)GVSViewDidLoad) {
        return;
    }
    GVSOriginalViewDidLoad = method_setImplementation(method, (IMP)GVSViewDidLoad);
}

__attribute__((constructor))
static void GVSBootstrap(void) {
    if (![NSBundle.mainBundle.bundleIdentifier isEqualToString:@"com.geode.launcher"]) {
        return;
    }
    dispatch_async(dispatch_get_main_queue(), ^{
        GVSInstallLauncherHook();
        [[NSNotificationCenter defaultCenter] addObserverForName:UIApplicationDidBecomeActiveNotification
                                                          object:nil
                                                           queue:NSOperationQueue.mainQueue
                                                      usingBlock:^(NSNotification *notification) {
            GVSInstallLauncherHook();
        }];
    });
}