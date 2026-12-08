#import <Foundation/Foundation.h>
#import <Preferences/PSListController.h>
#import <Preferences/PSSpecifier.h>

@interface GVSProfilePrefsListController : PSListController
@end

@implementation GVSProfilePrefsListController

- (NSArray *)specifiers {
    if (!_specifiers) {
        PSSpecifier *profile = [PSSpecifier preferenceSpecifierNamed:@"Active Profile"
                                                               target:self
                                                                  set:@selector(setPreferenceValue:specifier:)
                                                                  get:@selector(readPreferenceValue:)
                                                               detail:nil
                                                                 cell:PSEditTextCell
                                                                 edit:nil];
        [profile setProperty:@"ActiveProfile" forKey:@"key"];
        [profile setProperty:@"com.xthrx.gvs" forKey:@"defaults"];
        [profile setProperty:@"default" forKey:@"default"];
        [profile setProperty:@"Letters, numbers, hyphens or underscores" forKey:@"placeholder"];
        _specifiers = [@[profile] mutableCopy];
    }
    return _specifiers;
}

- (id)readPreferenceValue:(PSSpecifier *)specifier {
    NSString *key = [specifier propertyForKey:@"key"];
    NSString *domain = [specifier propertyForKey:@"defaults"];
    id value = [[NSUserDefaults alloc] initWithSuiteName:domain].dictionaryRepresentation[key];
    return value ?: [specifier propertyForKey:@"default"];
}

- (void)setPreferenceValue:(id)value specifier:(PSSpecifier *)specifier {
    NSString *key = [specifier propertyForKey:@"key"];
    NSString *domain = [specifier propertyForKey:@"defaults"];
    NSUserDefaults *defaults = [[NSUserDefaults alloc] initWithSuiteName:domain];
    [defaults setObject:value forKey:key];
    [defaults synchronize];
}

@end
