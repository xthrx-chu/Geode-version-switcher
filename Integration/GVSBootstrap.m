#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>

static IMP GVSOriginalSettingsNumberOfRows;
static IMP GVSOriginalSettingsCellForRow;
static IMP GVSOriginalSettingsDidSelect;
static IMP GVSOriginalShowSettings;

static NSInteger GVSOriginalRowsForSection(id host, UITableView *tableView, NSInteger section) {
    if (!GVSOriginalSettingsNumberOfRows) {
        return 0;
    }
    return ((NSInteger (*)(id, SEL, id, NSInteger))GVSOriginalSettingsNumberOfRows)(
        host,
        @selector(tableView:numberOfRowsInSection:),
        tableView,
        section
    );
}

static void GVSOpenSaveSwitcher(UIViewController *host) {
    Class entry = NSClassFromString(@"GVSInjectedEntry");
    SEL selector = NSSelectorFromString(@"presentSaveSwitcherFrom:");
    if (entry && [entry respondsToSelector:selector]) {
        ((void (*)(id, SEL, id))objc_msgSend)(entry, selector, host);
    }
}

static void GVSOpenVersionSwitcher(UIViewController *host) {
    Class entry = NSClassFromString(@"GVSInjectedEntry");
    SEL selector = NSSelectorFromString(@"presentFrom:");
    if (entry && [entry respondsToSelector:selector]) {
        ((void (*)(id, SEL, id))objc_msgSend)(entry, selector, host);
    }
}

static NSInteger GVSSettingsNumberOfRows(id self, SEL command, UITableView *tableView, NSInteger section) {
    NSInteger rows = ((NSInteger (*)(id, SEL, id, NSInteger))GVSOriginalSettingsNumberOfRows)(
        self, command, tableView, section
    );
    return section == 4 ? rows + 2 : rows;
}

static UITableViewCell *GVSSettingsCellForRow(id self, SEL command, UITableView *tableView, NSIndexPath *indexPath) {
    NSInteger advancedRows = GVSOriginalRowsForSection(self, tableView, 4);
    if (indexPath.section == 4 && indexPath.row == advancedRows + 1) {
        UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:nil];
        cell.textLabel.text = @"Geode Save Switcher";
        cell.detailTextLabel.text = @"Manage profiles, backups, import and export saves";
        cell.imageView.image = [UIImage systemImageNamed:@"externaldrive"];
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        return cell;
    }
    if (indexPath.section == 4 && indexPath.row == advancedRows) {
        UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:nil];
        cell.textLabel.text = @"Geode Version Switcher";
        cell.detailTextLabel.text = @"Manage installed game versions";
        cell.imageView.image = [UIImage systemImageNamed:@"arrow.triangle.2.circlepath"];
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        return cell;
    }
    return ((id (*)(id, SEL, id, id))GVSOriginalSettingsCellForRow)(self, command, tableView, indexPath);
}

static void GVSSettingsDidSelectRow(id self, SEL command, UITableView *tableView, NSIndexPath *indexPath) {
    NSInteger advancedRows = GVSOriginalRowsForSection(self, tableView, 4);
    if (indexPath.section == 4 && indexPath.row == advancedRows + 1) {
        [tableView deselectRowAtIndexPath:indexPath animated:YES];
        GVSOpenSaveSwitcher((UIViewController *)self);
        return;
    }
    if (indexPath.section == 4 && indexPath.row == advancedRows) {
        [tableView deselectRowAtIndexPath:indexPath animated:YES];
        GVSOpenVersionSwitcher((UIViewController *)self);
        return;
    }
    ((void (*)(id, SEL, id, id))GVSOriginalSettingsDidSelect)(self, command, tableView, indexPath);
}

static void GVSInstallMethodHook(Class target, SEL selector, IMP replacement, IMP *original) {
    Method method = class_getInstanceMethod(target, selector);
    if (!method || method_getImplementation(method) == replacement) {
        return;
    }
    *original = method_setImplementation(method, replacement);
}

static void GVSInstallSettingsHooks(void) {
    Class settingsClass = NSClassFromString(@"SettingsVC");
    if (!settingsClass) {
        return;
    }
    GVSInstallMethodHook(
        settingsClass,
        @selector(tableView:numberOfRowsInSection:),
        (IMP)GVSSettingsNumberOfRows,
        &GVSOriginalSettingsNumberOfRows
    );
    GVSInstallMethodHook(
        settingsClass,
        @selector(tableView:cellForRowAtIndexPath:),
        (IMP)GVSSettingsCellForRow,
        &GVSOriginalSettingsCellForRow
    );
    GVSInstallMethodHook(
        settingsClass,
        @selector(tableView:didSelectRowAtIndexPath:),
        (IMP)GVSSettingsDidSelectRow,
        &GVSOriginalSettingsDidSelect
    );
}

static void GVSShowSettings(id self, SEL command) {
    GVSInstallSettingsHooks();
    if (GVSOriginalShowSettings) {
        ((void (*)(id, SEL))GVSOriginalShowSettings)(self, command);
    }
}

static void GVSInstallLauncherHook(void) {
    Class rootClass = NSClassFromString(@"RootViewController");
    if (rootClass) {
        GVSInstallMethodHook(
            rootClass,
            @selector(showSettings),
            (IMP)GVSShowSettings,
            &GVSOriginalShowSettings
        );
    }
    GVSInstallSettingsHooks();
}

__attribute__((constructor))
static void GVSBootstrap(void) {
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
