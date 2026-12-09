#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <objc/message.h>
#import <dispatch/dispatch.h>
#import <objc/runtime.h>

@interface GVSGeodeHostRuntime : NSObject
@property(nonatomic, copy) NSString *lastErrorMessage;
@property(nonatomic, copy) NSString *selectedFolder;
- (NSURL *)documentsDirectoryURL;
- (NSURL *)saveDirectoryURL;
- (NSNumber *)isRuntimeAvailable;
- (void)prepareVersion:(NSString *)folderName completion:(void (^)(BOOL success, NSString *errorMessage))completion;
- (NSNumber *)prepareVersionSynchronously:(NSString *)folderName;
- (NSNumber *)launchSelectedGame;
@end

@implementation GVSGeodeHostRuntime

- (id)callClass:(NSString *)className selector:(SEL)selector {
    Class target = NSClassFromString(className);
    Method method = target ? class_getClassMethod(target, selector) : NULL;
    if (!method) {
        return nil;
    }
    id (*function)(id, SEL) = (id (*)(id, SEL))method_getImplementation(method);
    return function(target, selector);
}

- (BOOL)callClassBool:(NSString *)className selector:(SEL)selector {
    Class target = NSClassFromString(className);
    Method method = target ? class_getClassMethod(target, selector) : NULL;
    if (!method) {
        return NO;
    }
    BOOL (*function)(id, SEL) = (BOOL (*)(id, SEL))method_getImplementation(method);
    return function(target, selector);
}

- (id)callClass:(NSString *)className selector:(SEL)selector object:(id)object {
    Class target = NSClassFromString(className);
    Method method = target ? class_getClassMethod(target, selector) : NULL;
    if (!method) {
        return nil;
    }
    id (*function)(id, SEL, id) = (id (*)(id, SEL, id))method_getImplementation(method);
    return function(target, selector, object);
}

- (NSURL *)documentsDirectoryURL {
    NSURL *hostDocuments = [self callClass:@"LCPath" selector:@selector(docPath)];
    if ([hostDocuments isKindOfClass:NSURL.class]) {
        return hostDocuments;
    }
    return [[NSFileManager.defaultManager URLsForDirectory:NSDocumentDirectory inDomains:NSUserDomainMask] lastObject];
}

- (NSNumber *)isRuntimeAvailable {
    Class root = NSClassFromString(@"RootViewController");
    Class utils = NSClassFromString(@"Utils");
    Class launcher = NSClassFromString(@"LCUtils");
    Class paths = NSClassFromString(@"LCPath");
    Class appInfo = NSClassFromString(@"LCAppInfo");
    Class shared = NSClassFromString(@"GCSharedUtils");
    BOOL classes = root && utils && launcher && paths && appInfo && shared;
    BOOL selectors = classes &&
        class_getClassMethod(utils, @selector(isSandboxed)) &&
        class_getClassMethod(utils, @selector(getPrefs)) &&
        class_getClassMethod(paths, @selector(docPath)) &&
        class_getClassMethod(paths, @selector(bundlePath)) &&
        class_getClassMethod(paths, @selector(dataPath)) &&
        class_getClassMethod(launcher, @selector(launchToGuestApp)) &&
        class_getClassMethod(shared, @selector(launchToGuestApp)) &&
        class_getClassMethod(shared, @selector(findDefaultContainerWithBundleId:)) &&
        class_getInstanceMethod(appInfo, @selector(initWithBundlePath:)) &&
        class_getInstanceMethod(appInfo, @selector(patchExecAndSignIfNeedWithCompletionHandler:progressHandler:forceSign:blockMainThread:));
    BOOL sandboxed = selectors && [self callClassBool:@"Utils" selector:@selector(isSandboxed)];
    return @(selectors && sandboxed);
}

- (NSURL *)saveDirectoryURL {
    NSURL *dataRoot = [self callClass:@"LCPath" selector:@selector(dataPath)];
    if (![dataRoot isKindOfClass:NSURL.class]) {
        return nil;
    }
    NSArray<NSString *> *candidates = @[
        @"",
        @"Documents",
        @"Library/Application Support/GeometryDash"
    ];
    NSSet<NSString *> *allowed = [NSSet setWithArray:@[
        @"CCGameManager.dat", @"CCLocalLevels.dat",
        @"CCGameManager.dat.bak", @"CCLocalLevels.dat.bak"
    ]];
    for (NSString *relativePath in candidates) {
        NSURL *candidate = [dataRoot URLByAppendingPathComponent:relativePath isDirectory:YES];
        NSArray<NSString *> *contents = [NSFileManager.defaultManager contentsOfDirectoryAtPath:candidate.path error:nil];
        NSSet<NSString *> *names = [NSSet setWithArray:contents ?: @[]];
        BOOL containsOnlySaveFiles = YES;
        for (NSString *name in names) {
            if (![allowed containsObject:name]) {
                containsOnlySaveFiles = NO;
                break;
            }
        }
        if (![names containsObject:@"CCGameManager.dat"] ||
            ![names containsObject:@"CCLocalLevels.dat"] ||
            !containsOnlySaveFiles) {
            continue;
        }
        NSString *managerPath = [candidate URLByAppendingPathComponent:@"CCGameManager.dat"].path;
        NSString *levelsPath = [candidate URLByAppendingPathComponent:@"CCLocalLevels.dat"].path;
        NSDictionary *managerAttributes = [NSFileManager.defaultManager attributesOfItemAtPath:managerPath error:nil];
        NSDictionary *levelsAttributes = [NSFileManager.defaultManager attributesOfItemAtPath:levelsPath error:nil];
        if ([managerAttributes[NSFileType] isEqual:NSFileTypeRegular] &&
            [levelsAttributes[NSFileType] isEqual:NSFileTypeRegular]) {
            return candidate;
        }
    }
    return nil;
}

- (void)prepareVersion:(NSString *)folderName completion:(void (^)(BOOL, NSString *))completion {
    self.lastErrorMessage = nil;
    if (![[self isRuntimeAvailable] boolValue]) {
        NSString *message = @"This Geode build does not expose the sandboxed LiveContainer launch runtime.";
        self.lastErrorMessage = message;
        completion(NO, message);
        return;
    }
    if (folderName.length == 0 || [folderName containsString:@"/"] || [folderName containsString:@"\\"]) {
        NSString *message = @"The staged application name is invalid.";
        self.lastErrorMessage = message;
        completion(NO, message);
        return;
    }

    NSURL *documents = [self documentsDirectoryURL];
    NSURL *applications = [documents URLByAppendingPathComponent:@"Applications" isDirectory:YES];
    NSURL *application = [applications URLByAppendingPathComponent:folderName isDirectory:YES];
    NSString *expectedPrefix = [applications.path stringByAppendingString:@"/"];
    if (![application.path hasPrefix:expectedPrefix]) {
        NSString *message = @"The staged application is outside Geode's Applications directory.";
        self.lastErrorMessage = message;
        completion(NO, message);
        return;
    }

    NSString *infoPath = [[application URLByAppendingPathComponent:@"Info.plist"] path];
    NSDictionary *bundleInfo = [NSDictionary dictionaryWithContentsOfFile:infoPath];
    NSString *bundleIdentifier = bundleInfo[@"CFBundleIdentifier"];
    NSString *executable = bundleInfo[@"CFBundleExecutable"];
    if (![bundleIdentifier isEqualToString:@"com.robtop.geometryjump"] ||
        executable.length == 0 ||
        [executable containsString:@"/"] ||
        [executable containsString:@"\\"] ||
        [executable isEqualToString:@"."] ||
        [executable isEqualToString:@".."] ||
        ![NSFileManager.defaultManager fileExistsAtPath:[[application URLByAppendingPathComponent:executable] path]]) {
        NSString *message = @"The staged bundle is not a complete Geometry Dash application.";
        self.lastErrorMessage = message;
        completion(NO, message);
        return;
    }

    NSString *bundleName = [self callClass:@"Utils" selector:@selector(gdBundleName)];
    NSURL *bundleRoot = [self callClass:@"LCPath" selector:@selector(bundlePath)];
    NSURL *originalBundle = [bundleRoot isKindOfClass:NSURL.class] && bundleName.length > 0
        ? [bundleRoot URLByAppendingPathComponent:bundleName isDirectory:YES]
        : nil;
    NSString *originalMetadataPath = [[originalBundle URLByAppendingPathComponent:@"LCAppInfo.plist"] path];
    NSMutableDictionary *metadata = [NSMutableDictionary dictionaryWithContentsOfFile:originalMetadataPath];
    if (!metadata) {
        metadata = [NSMutableDictionary dictionary];
    }
    if ([metadata[@"LCDataUUID"] length] == 0) {
        NSString *dataUUID = [self callClass:@"GCSharedUtils"
                                    selector:@selector(findDefaultContainerWithBundleId:)
                                      object:@"com.robtop.geometryjump"];
        if (dataUUID.length == 0) {
            NSString *message = @"Geode could not resolve the existing Geometry Dash data container.";
            self.lastErrorMessage = message;
            completion(NO, message);
            return;
        }
        metadata[@"LCDataUUID"] = dataUUID;
    }

    Class appInfoClass = NSClassFromString(@"LCAppInfo");
    SEL initSelector = @selector(initWithBundlePath:);
    if (!appInfoClass) {
        NSString *message = @"The Geode LiveContainer application metadata API is unavailable.";
        self.lastErrorMessage = message;
        completion(NO, message);
        return;
    }
    Method initMethod = class_getInstanceMethod(appInfoClass, initSelector);
    if (!initMethod) {
        NSString *message = @"The Geode LiveContainer application metadata API is unavailable.";
        self.lastErrorMessage = message;
        completion(NO, message);
        return;
    }
    id (*initFunction)(id, SEL, id) = (id (*)(id, SEL, id))method_getImplementation(initMethod);
    id appInfo = initFunction([appInfoClass alloc], initSelector, application.path);
    if (!appInfo) {
        NSString *message = @"Geode could not initialize metadata for the staged application.";
        self.lastErrorMessage = message;
        completion(NO, message);
        return;
    }
    ((void (*)(id, SEL, id))objc_msgSend)(appInfo, @selector(setDataUUID:), metadata[@"LCDataUUID"]);
    ((void (*)(id, SEL))objc_msgSend)(appInfo, @selector(save));
    NSDictionary *preparedInfo = [NSDictionary dictionaryWithContentsOfFile:infoPath];
    NSString *preparedExecutable = preparedInfo[@"CFBundleExecutable"];
    if (![preparedExecutable isEqualToString:@"GeometryJump"] ||
        ![NSFileManager.defaultManager fileExistsAtPath:[[application URLByAppendingPathComponent:@"GeometryJump"] path]]) {
        NSString *message = @"This IPA does not contain the GeometryJump executable required by this Geode fork.";
        self.lastErrorMessage = message;
        completion(NO, message);
        return;
    }

    void (^finish)(BOOL, NSString *) = ^(BOOL success, NSString *errorMessage) {
        if (!success) {
            self.lastErrorMessage = errorMessage ?: @"Geode could not prepare or sign the staged application.";
            completion(NO, self.lastErrorMessage);
            return;
        }
        completion(YES, nil);
    };
    void (^progress)(NSProgress *) = ^(NSProgress *value) {};
    SEL patchSelector = @selector(patchExecAndSignIfNeedWithCompletionHandler:progressHandler:forceSign:blockMainThread:);
    ((void (*)(id, SEL, id, id, BOOL, BOOL))objc_msgSend)(appInfo, patchSelector, finish, progress, NO, NO);
}

- (NSNumber *)prepareVersionSynchronously:(NSString *)folderName {
    dispatch_semaphore_t semaphore = dispatch_semaphore_create(0);
    __block BOOL success = NO;
    [self prepareVersion:folderName completion:^(BOOL result, NSString *errorMessage) {
        success = result;
        if (!result) {
            self.lastErrorMessage = errorMessage;
        }
        dispatch_semaphore_signal(semaphore);
    }];
    long waitResult = dispatch_semaphore_wait(semaphore, dispatch_time(DISPATCH_TIME_NOW, 120 * NSEC_PER_SEC));
    if (waitResult != 0) {
        self.lastErrorMessage = @"Geode did not finish preparing the staged application within two minutes.";
        return @NO;
    }
    if (!success) {
        return @NO;
    }
    NSUserDefaults *preferences = [self callClass:@"Utils" selector:@selector(getPrefs)];
    if (![preferences isKindOfClass:NSUserDefaults.class]) {
        self.lastErrorMessage = @"Geode launcher preferences are unavailable.";
        return @NO;
    }
    [preferences setObject:folderName forKey:@"selected"];
    [preferences setObject:@"GeometryDash" forKey:@"selectedContainer"];
    [preferences synchronize];
    self.selectedFolder = folderName;
    return @YES;
}

- (NSNumber *)launchSelectedGame {
    self.lastErrorMessage = nil;
    if (self.selectedFolder.length == 0) {
        self.lastErrorMessage = @"Select and prepare a game version first.";
        return @NO;
    }
    BOOL launched = [self callClassBool:@"LCUtils" selector:@selector(launchToGuestApp)];
    if (!launched) {
        self.lastErrorMessage = @"LiveContainer did not accept the launch request. Check its JIT and launch settings.";
    }
    return @(launched);
}

@end