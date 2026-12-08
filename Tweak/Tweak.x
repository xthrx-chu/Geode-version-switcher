#import <Foundation/Foundation.h>
#import <CoreFoundation/CoreFoundation.h>

static NSString * const GVSPreferencesDomain = @"com.xthrx.gvs";
static NSString * const GVSProfileKey = @"ActiveProfile";
static NSString * const GVSBundleIdentifier = @"com.robtop.geometryjump";

static BOOL GVSIsTargetProcess(void) {
    return [NSBundle.mainBundle.bundleIdentifier isEqualToString:GVSBundleIdentifier];
}

static NSString *GVSActiveProfile(void) {
    CFPropertyListRef raw = CFPreferencesCopyAppValue((__bridge CFStringRef)GVSProfileKey,
                                                       (__bridge CFStringRef)GVSPreferencesDomain);
    NSString *candidate = CFBridgingRelease(raw);
    if (![candidate isKindOfClass:NSString.class] || candidate.length == 0) {
        return @"default";
    }

    NSCharacterSet *allowed = [NSCharacterSet characterSetWithCharactersInString:
                               @"abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-_"];
    NSString *sanitized = [[candidate componentsSeparatedByCharactersInSet:allowed.invertedSet]
                           componentsJoinedByString:@""];
    return sanitized.length > 0 ? [sanitized substringToIndex:MIN(sanitized.length, 64)] : @"default";
}

static NSString *GVSProfilePath(NSString *basePath, NSString *leaf, BOOL create) {
    if (basePath.length == 0 || [basePath containsString:@"/.gvs-profiles/"] || ![basePath hasPrefix:NSHomeDirectory()]) return basePath;

    NSString *profilePath = [[[[basePath stringByAppendingPathComponent:@".gvs-profiles"]
                              stringByAppendingPathComponent:GVSActiveProfile()]
                             stringByAppendingPathComponent:leaf] copy];
    if (create) {
        NSError *error = nil;
        if (![NSFileManager.defaultManager createDirectoryAtPath:profilePath
                                     withIntermediateDirectories:YES
                                                      attributes:nil
                                                           error:&error]) {
            NSLog(@"[GVSProfileIsolation] Could not create profile directory %@: %@", profilePath, error);
            return basePath;
        }
    }
    return profilePath;
}

static NSURL *GVSProfileURL(NSURL *baseURL, NSString *leaf, BOOL create) {
    if (!baseURL.isFileURL) return baseURL;
    NSString *path = GVSProfilePath(baseURL.path, leaf, create);
    return [NSURL fileURLWithPath:path isDirectory:YES];
}

%hook NSFileManager

- (NSURL *)URLForDirectory:(NSSearchPathDirectory)directory
                  inDomain:(NSSearchPathDomainMask)domain
         appropriateForURL:(NSURL *)appropriateForURL
                    create:(BOOL)shouldCreate
                     error:(NSError **)error {
    NSURL *original = %orig;
    if (!GVSIsTargetProcess() || domain != NSUserDomainMask || !original) return original;

    if (directory == NSDocumentDirectory) {
        return GVSProfileURL(original, @"Documents", shouldCreate);
    }
    if (directory == NSApplicationSupportDirectory) {
        return GVSProfileURL(original, @"Application Support", shouldCreate);
    }
    return original;
}

- (NSArray<NSURL *> *)URLsForDirectory:(NSSearchPathDirectory)directory
                             inDomains:(NSSearchPathDomainMask)domainMask {
    NSArray<NSURL *> *originals = %orig;
    if (!GVSIsTargetProcess() || !(domainMask & NSUserDomainMask) || originals.count == 0) return originals;

    NSString *leaf = nil;
    if (directory == NSDocumentDirectory) leaf = @"Documents";
    if (directory == NSApplicationSupportDirectory) leaf = @"Application Support";
    if (!leaf) return originals;

    NSMutableArray<NSURL *> *redirected = [NSMutableArray arrayWithCapacity:originals.count];
    for (NSURL *url in originals) {
        [redirected addObject:GVSProfileURL(url, leaf, YES)];
    }
    return redirected;
}

%end

%hookf(NSArray *, NSSearchPathForDirectoriesInDomains,
       NSSearchPathDirectory directory, NSSearchPathDomainMask domainMask) {
    NSArray *originals = %orig;
    if (!GVSIsTargetProcess() || !(domainMask & NSUserDomainMask) || originals.count == 0) {
        return originals;
    }

    NSString *leaf = nil;
    if (directory == NSDocumentDirectory) leaf = @"Documents";
    if (directory == NSApplicationSupportDirectory) leaf = @"Application Support";
    if (!leaf) return originals;

    NSMutableArray *redirected = [NSMutableArray arrayWithCapacity:originals.count];
    for (NSString *path in originals) {
        [redirected addObject:GVSProfilePath(path, leaf, YES)];
    }
    return redirected;
}
%end

%ctor {
    @autoreleasepool {
        if (GVSIsTargetProcess()) {
            NSLog(@"[GVSProfileIsolation] Active profile: %@", GVSActiveProfile());
        }
    }
}
