#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <objc/message.h>
#import <objc/runtime.h>

@interface GVSGeodeHostRuntime : NSObject
@property(nonatomic, copy) NSString *lastErrorMessage;
@property(nonatomic, copy) NSString *selectedFolder;
- (NSURL *)documentsDirectoryURL;
- (NSURL *)saveDirectoryURL;
- (NSNumber *)isRuntimeAvailable;
- (NSNumber *)selectVersion:(NSString *)folderName;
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
    return [[NSFileManager.defaultManager URLsForDirectory:NSDocumentDirectory inDomains:NSUserDomainMask] lastObject];
}

- (NSNumber *)isRuntimeAvailable {
    BOOL launcher = [NSBundle.mainBundle.bundleIdentifier isEqualToString:@"com.geode.launcher"];
    BOOL classes = NSClassFromString(@"Utils") && NSClassFromString(@"LCUtils") &&
        NSClassFromString(@"LCPath") && NSClassFromString(@"LCAppInfo");
    BOOL sandboxed = classes && [self callClassBool:@"Utils" selector:@selector(isSandboxed)];
    return @(launcher && classes && sandboxed);
}

- (NSURL *)saveDirectoryURL {
    NSURL *dataRoot = [self callClass:@"LCPath" selector:@selector(dataPath)];
    if (![dataRoot isKindOfClass:NSURL.class]) {
        return nil;
    }
    NSArray<NSString *> *candidates = @[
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
        if (![contents containsObject:@"CCGameManager.dat"] ||
            ![contents containsObject:@"CCLocalLevels.dat"] ||
            ![allowed isSupersetOfSet:[NSSet setWithArray:contents]]) {
            continue;
        }
        return candidate;
    }
    return nil;
}

- (NSNumber *)selectVersion:(NSString *)folderName {
    self.lastErrorMessage = nil;
    if (![self.isRuntimeAvailable boolValue]) {
        self.lastErrorMessage = @"This Geode build does not expose the sandboxed LiveContainer launch runtime.";
        return @NO;
    }
    if (folderName.length == 0 || [folderName containsString:@"/"] || [folderName containsString:@"\\\\"]) {
        self.lastErrorMessage = @"The staged application name is invalid.";
        return @NO;
    }

    NSURL *documents = [self documentsDirectoryURL];
    NSURL *applications = [documents URLByAppendingPathComponent:@"Applications" isDirectory:YES];
    NSURL *application = [applications URLByAppendingPathComponent:folderName isDirectory:YES];
    NSString *expectedPrefix = [applications.path stringByAppendingString:@"/"];
    if (![application.path hasPrefix:expectedPrefix]) {
        self.lastErrorMessage = @"The staged application is outside Geode's Applications directory.";
        return @NO;
    }

    NSString *infoPath = [[application URLByAppendingPathComponent:@"Info.plist"] path];
    NSDictionary *appInfo = [NSDictionary dictionaryWithContentsOfFile:infoPath];
    NSString *bundleIdentifier = appInfo[@"CFBundleIdentifier"];
    NSString *executable = appInfo[@"CFBundleExecutable"];
    if (![bundleIdentifier isEqualToString:@"com.robtop.geometryjump"] ||
        executable.length == 0 ||
        ![NSFileManager.defaultManager fileExistsAtPath:[[application URLByAppendingPathComponent:executable] path]]) {
        self.lastErrorMessage = @"The staged bundle is not a complete Geometry Dash application.";
        return @NO;
    }

    Class utilsClass = NSClassFromString(@"Utils");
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
            self.lastErrorMessage = @"Geode could not resolve the existing Geometry Dash data container.";
            return @NO;
        }
        metadata[@"LCDataUUID"] = dataUUID;
    }
    NSString *metadataPath = [[application URLByAppendingPathComponent:@"LCAppInfo.plist"] path];
    if (![metadata writeToFile:metadataPath atomically:YES]) {
        self.lastErrorMessage = @"Geode could not write LiveContainer metadata for this version.";
        return @NO;
    }

    NSUserDefaults *preferences = [self callClass:@"Utils" selector:@selector(getPrefs)];
    if (![preferences isKindOfClass:NSUserDefaults.class]) {
        self.lastErrorMessage = @"Geode launcher preferences are unavailable.";
        return @NO;
    }
    NSString *container = [preferences stringForKey:@"selectedContainer"];
    [preferences setObject:folderName forKey:@"selected"];
    [preferences setObject:container.length > 0 ? container : @"GeometryDash" forKey:@"selectedContainer"];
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