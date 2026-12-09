#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>

static char GVSButtonTargetKey;
static IMP GVSOriginalViewDidLoad;
static IMP GVSOriginalViewDidAppear;

@interface GVSInjectedButtonTarget : NSObject
@property(nonatomic, weak) UIViewController *host;
- (void)openVersions:(id)sender;
@end

@implementation GVSInjectedButtonTarget
- (void)openVersions:(id)sender {
    if (!self.host) {
        return;
    }
    Class entry = NSClassFromString(@"GVSInjectedEntry");
    SEL selector = NSSelectorFromString(@"presentFrom:");
    if (entry && [entry respondsToSelector:selector]) {
        ((void (*)(id, SEL, id))objc_msgSend)(entry, selector, self.host);
    }
}
@end

static void GVSAddButton(UIViewController *host) {
    Class rootClass = NSClassFromString(@"RootViewController");
    if (!rootClass || ![host isKindOfClass:rootClass]) {
        return;
    }
    for (UIView *subview in host.view.subviews) {
        if ([subview.accessibilityIdentifier isEqualToString:@"com.xthrx.gvs.launcher-button"]) {
            return;
        }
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
    GVSInjectedButtonTarget *target = objc_getAssociatedObject(host, &GVSButtonTargetKey);
    if (!target) {
        target = [GVSInjectedButtonTarget new];
        objc_setAssociatedObject(host, &GVSButtonTargetKey, target, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    target.host = host;
    [button addTarget:target action:@selector(openVersions:) forControlEvents:UIControlEventTouchUpInside];
    [host.view addSubview:button];
    [NSLayoutConstraint activateConstraints:@[
        [button.leadingAnchor constraintEqualToAnchor:host.view.safeAreaLayoutGuide.leadingAnchor constant:16.0],
        [button.topAnchor constraintEqualToAnchor:host.view.safeAreaLayoutGuide.topAnchor constant:12.0],
        [button.heightAnchor constraintEqualToConstant:42.0],
        [button.widthAnchor constraintGreaterThanOrEqualToConstant:112.0]
    ]];
}

static void GVSVisitController(UIViewController *controller, Class rootClass) {
    if (!controller) {
        return;
    }
    if ([controller isKindOfClass:rootClass]) {
        GVSAddButton(controller);
    }
    if (controller.presentedViewController) {
        GVSVisitController(controller.presentedViewController, rootClass);
    }
    if (controller.navigationController.visibleViewController &&
        controller.navigationController.visibleViewController != controller) {
        GVSVisitController(controller.navigationController.visibleViewController, rootClass);
    }
    if (controller.tabBarController.selectedViewController &&
        controller.tabBarController.selectedViewController != controller) {
        GVSVisitController(controller.tabBarController.selectedViewController, rootClass);
    }
    for (UIViewController *child in controller.childViewControllers) {
        GVSVisitController(child, rootClass);
    }
}

static void GVSAttachToVisibleRootController(void) {
    Class rootClass = NSClassFromString(@"RootViewController");
    if (!rootClass) {
        return;
    }
    for (UIWindow *window in UIApplication.sharedApplication.windows) {
        GVSVisitController(window.rootViewController, rootClass);
    }
}

static void GVSViewDidLoad(id self, SEL command) {
    if (GVSOriginalViewDidLoad) {
        ((void (*)(id, SEL))GVSOriginalViewDidLoad)(self, command);
    }
    dispatch_async(dispatch_get_main_queue(), ^{
        GVSAddButton((UIViewController *)self);
    });
}

static void GVSViewDidAppear(id self, SEL command, BOOL animated) {
    if (GVSOriginalViewDidAppear) {
        ((void (*)(id, SEL, BOOL))GVSOriginalViewDidAppear)(self, command, animated);
    }
    dispatch_async(dispatch_get_main_queue(), ^{
        GVSAddButton((UIViewController *)self);
    });
}

static void GVSInstallMethodHook(Class target, SEL selector, IMP replacement, IMP *original) {
    Method method = class_getInstanceMethod(target, selector);
    if (!method || method_getImplementation(method) == replacement) {
        return;
    }
    const char *types = method_getTypeEncoding(method);
    IMP previous = method_getImplementation(method);
    if (class_addMethod(target, selector, replacement, types)) {
        *original = previous;
    } else {
        *original = method_setImplementation(method, replacement);
    }
}

static void GVSInstallLauncherHook(void) {
    Class rootClass = NSClassFromString(@"RootViewController");
    if (!rootClass) {
        return;
    }
    GVSInstallMethodHook(rootClass, @selector(viewDidLoad), (IMP)GVSViewDidLoad, &GVSOriginalViewDidLoad);
    GVSInstallMethodHook(rootClass, @selector(viewDidAppear:), (IMP)GVSViewDidAppear, &GVSOriginalViewDidAppear);
}

__attribute__((constructor))
static void GVSBootstrap(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        GVSInstallLauncherHook();
        GVSAttachToVisibleRootController();
        [[NSNotificationCenter defaultCenter] addObserverForName:UIApplicationDidBecomeActiveNotification
                                                          object:nil
                                                           queue:NSOperationQueue.mainQueue
                                                      usingBlock:^(NSNotification *notification) {
            GVSInstallLauncherHook();
            GVSAttachToVisibleRootController();
        }];
    });
}
