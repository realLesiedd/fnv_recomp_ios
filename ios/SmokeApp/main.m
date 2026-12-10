#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import <pthread.h>
#import <sys/mman.h>
#import <sys/stat.h>
#import <fcntl.h>
#import <unistd.h>
#import <stdint.h>
#import <errno.h>
#import <string.h>
#import "FNVMetalView.h"

@interface SmokeViewController : UIViewController <UIDocumentPickerDelegate>
@end

extern void fnv_ios_platform_attach(FNVMetalView *view);
extern int fnv_ios_run_present_test(void);

static const unsigned long long kSupportedGogExeSize = 16084808ULL;

static NSString *GameInputDirectory(void) {
    NSString *docs = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
    return [docs stringByAppendingPathComponent:@"GameInput"];
}

static NSString *RunAddressSpaceTest(void) {
    const size_t windowSize = (size_t)1ull << 32;
    const size_t pageSize = (size_t)sysconf(_SC_PAGESIZE);
    void *window = mmap(NULL, windowSize, PROT_NONE, MAP_PRIVATE | MAP_ANON, -1, 0);
    if (window == MAP_FAILED) return [NSString stringWithFormat:@"FAIL — mmap(4 GiB): %s", strerror(errno)];
    BOOL committed = mprotect(window, pageSize, PROT_READ | PROT_WRITE) == 0;
    BOOL roundTrip = NO;
    if (committed) { volatile uint32_t *word = (volatile uint32_t *)window; *word = 0x46564E31u; roundTrip = *word == 0x46564E31u; }
    BOOL replaced = NO;
    if (committed && roundTrip) { void *p = mmap(window, pageSize, PROT_NONE, MAP_PRIVATE | MAP_ANON | MAP_FIXED, -1, 0); replaced = p == window; }
    munmap(window, windowSize);
    if (!committed) return @"FAIL — mprotect could not commit a page in the 4 GiB reservation";
    if (!roundTrip) return @"FAIL — memory write/read check failed";
    if (!replaced) return @"FAIL — MAP_FIXED page replacement failed";
    return @"PASS — reserved 4 GiB, committed a page, verified memory, and replaced the page";
}
static void *SmokeThread(void *context) { return context; }
static NSString *RunThreadTest(void) {
    pthread_t thread; void *expected = (void *)0xF00D; void *actual = NULL;
    int created = pthread_create(&thread, NULL, SmokeThread, expected);
    if (created != 0) return [NSString stringWithFormat:@"FAIL — pthread_create: %d", created];
    int joined = pthread_join(thread, &actual);
    if (joined != 0 || actual != expected) return @"FAIL — pthread join/result mismatch";
    return @"PASS — pthread create/join";
}
extern int fnv_runtime_vm_smoke(void);
static NSString *RunRuntimeMemoryTest(void) {
    int result = fnv_runtime_vm_smoke();
    return result == 0 ? @"PASS — production mem.c reserved 4 GiB, committed, queried, and released guest memory"
                       : [NSString stringWithFormat:@"FAIL — production mem.c test code %d", result];
}
static NSString *RunMetalPresentationTest(void) {
    return fnv_ios_run_present_test() ? @"PASS — FNV platform layer uploaded BGRA frames and presented them through native Metal"
                                      : @"FAIL — CAMetalLayer presentation failed";
}
static NSString *RunDocumentsTest(void) {
    NSString *docs = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
    if (docs.length == 0) return @"FAIL — Documents directory unavailable";
    NSString *path = [docs stringByAppendingPathComponent:@"fnv-ios-smoke.txt"];
    NSString *payload = @"FNV iOS sandbox write/read OK"; NSError *error = nil;
    if (![payload writeToFile:path atomically:YES encoding:NSUTF8StringEncoding error:&error])
        return [NSString stringWithFormat:@"FAIL — %@", error.localizedDescription ?: @"write failed"];
    NSString *readback = [NSString stringWithContentsOfFile:path encoding:NSUTF8StringEncoding error:&error];
    return [readback isEqualToString:payload] ? @"PASS — Documents write/read" : @"FAIL — Documents readback mismatch";
}

@implementation SmokeViewController {
    UITextView *_results;
    UILabel *_summary;
    FNVMetalView *_metalView;
    UILabel *_exeStatus;
    UILabel *_dataStatus;
    NSInteger _pendingImport; // 1 = decrypted executable, 2 = game Data folder
}

- (UIButton *)makeButton:(NSString *)title action:(SEL)action {
    UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
    [button setTitle:title forState:UIControlStateNormal];
    button.titleLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];
    button.backgroundColor = [UIColor colorWithRed:0.20 green:0.43 blue:0.68 alpha:1.0];
    [button setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    button.layer.cornerRadius = 9;
    [button addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    [button.heightAnchor constraintEqualToConstant:44].active = YES;
    return button;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor colorWithRed:0.055 green:0.075 blue:0.105 alpha:1.0];

    UILabel *title = [[UILabel alloc] init];
    title.text = @"Fallout: New Vegas — iOS";
    title.textColor = UIColor.whiteColor;
    title.font = [UIFont systemFontOfSize:25 weight:UIFontWeightBold];
    title.numberOfLines = 2;

    UILabel *subtitle = [[UILabel alloc] init];
    subtitle.text = [NSString stringWithFormat:@"ARM64 + native Metal · %@", NSProcessInfo.processInfo.operatingSystemVersionString];
    subtitle.textColor = [UIColor colorWithWhite:0.78 alpha:1.0];
    subtitle.font = [UIFont systemFontOfSize:14];

    _metalView = [[FNVMetalView alloc] initWithFrame:CGRectMake(0, 0, 0, 0)];
    _metalView.layer.cornerRadius = 10; _metalView.layer.masksToBounds = YES;

    UILabel *importTitle = [[UILabel alloc] init];
    importTitle.text = @"Import your own game files";
    importTitle.textColor = UIColor.whiteColor;
    importTitle.font = [UIFont systemFontOfSize:19 weight:UIFontWeightBold];

    UILabel *privacy = [[UILabel alloc] init];
    privacy.text = @"Select these separately. Files are copied into this app's private storage and are never uploaded.";
    privacy.textColor = [UIColor colorWithWhite:0.72 alpha:1.0];
    privacy.font = [UIFont systemFontOfSize:13]; privacy.numberOfLines = 0;

    _exeStatus = [[UILabel alloc] init];
    _exeStatus.textColor = [UIColor colorWithWhite:0.85 alpha:1.0];
    _exeStatus.font = [UIFont systemFontOfSize:13]; _exeStatus.numberOfLines = 2;
    _dataStatus = [[UILabel alloc] init];
    _dataStatus.textColor = [UIColor colorWithWhite:0.85 alpha:1.0];
    _dataStatus.font = [UIFont systemFontOfSize:13]; _dataStatus.numberOfLines = 2;

    UIButton *exeButton = [self makeButton:@"Import decrypted FalloutNV.exe" action:@selector(importExecutable)];
    UIButton *dataButton = [self makeButton:@"Import game Data folder" action:@selector(importDataFolder)];

    _summary = [[UILabel alloc] init];
    _summary.textColor = UIColor.whiteColor;
    _summary.font = [UIFont systemFontOfSize:16 weight:UIFontWeightSemibold];

    _results = [[UITextView alloc] init];
    _results.editable = NO; _results.selectable = YES;
    _results.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.07];
    _results.textColor = [UIColor colorWithWhite:0.94 alpha:1.0];
    _results.font = [UIFont monospacedSystemFontOfSize:14 weight:UIFontWeightRegular];
    _results.layer.cornerRadius = 12;
    _results.textContainerInset = UIEdgeInsetsMake(12, 12, 12, 12);

    UIButton *run = [self makeButton:@"Run platform checks again" action:@selector(runChecks)];

    UILabel *note = [[UILabel alloc] init];
    note.text = @"Engineering build: game execution and rendering are not connected yet. Use FalloutNV.exe 1.4.0.525 from the DRM-free GOG release; Steam's executable is encrypted and cannot be used for recompilation. The Steam Data folder is supported. Imported files stay local.";
    note.textColor = [UIColor colorWithWhite:0.68 alpha:1.0];
    note.font = [UIFont systemFontOfSize:12]; note.numberOfLines = 0;

    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[
        title, subtitle, _metalView, importTitle, privacy, exeButton, _exeStatus,
        dataButton, _dataStatus, _summary, _results, run, note
    ]];
    stack.axis = UILayoutConstraintAxisVertical; stack.spacing = 10; stack.translatesAutoresizingMaskIntoConstraints = NO;

    UIScrollView *scroll = [[UIScrollView alloc] init];
    scroll.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:scroll]; [scroll addSubview:stack];
    [NSLayoutConstraint activateConstraints:@[
        [scroll.leadingAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.leadingAnchor],
        [scroll.trailingAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.trailingAnchor],
        [scroll.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
        [scroll.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor],
        [stack.leadingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.leadingAnchor constant:22],
        [stack.trailingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.trailingAnchor constant:-22],
        [stack.topAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.topAnchor constant:16],
        [stack.bottomAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.bottomAnchor constant:-16],
        [stack.widthAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.widthAnchor constant:-44],
        [_metalView.heightAnchor constraintEqualToConstant:112],
        [_results.heightAnchor constraintGreaterThanOrEqualToConstant:145]
    ]];

    fnv_ios_platform_attach(_metalView);
    [self refreshImportStatus];
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    [self runChecks];
}

- (void)refreshImportStatus {
    NSFileManager *fm = NSFileManager.defaultManager;
    NSString *root = GameInputDirectory();
    NSString *exe = [root stringByAppendingPathComponent:@"FalloutNV.exe"];
    NSString *data = [root stringByAppendingPathComponent:@"Data"];
    NSDictionary *exeAttrs = [fm attributesOfItemAtPath:exe error:nil];
    NSArray *items = [fm contentsOfDirectoryAtPath:data error:nil];
    if (!exeAttrs) {
        _exeStatus.text = @"Executable: not imported";
    } else {
        unsigned long long size = [exeAttrs[NSFileSize] unsignedLongLongValue];
        _exeStatus.text = size == kSupportedGogExeSize
            ? [NSString stringWithFormat:@"Executable: imported locally · %.1f MB · fingerprint check still required", size / 1048576.0]
            : [NSString stringWithFormat:@"Executable: unsupported file size · %.1f MB", size / 1048576.0];
    }
    _dataStatus.text = items.count ? [NSString stringWithFormat:@"Game Data: imported locally · %lu top-level items", (unsigned long)items.count]
                                   : @"Game Data: not imported";
}

- (void)importExecutable {
    _pendingImport = 1;
    UIDocumentPickerViewController *picker = [[UIDocumentPickerViewController alloc] initForOpeningContentTypes:@[[UTType typeWithIdentifier:@"public.item"]] asCopy:NO];
    picker.delegate = self; picker.allowsMultipleSelection = NO;
    [self presentViewController:picker animated:YES completion:nil];
}

- (void)importDataFolder {
    _pendingImport = 2;
    UIDocumentPickerViewController *picker = [[UIDocumentPickerViewController alloc] initForOpeningContentTypes:@[[UTType typeWithIdentifier:@"public.folder"]] asCopy:NO];
    picker.delegate = self; picker.allowsMultipleSelection = NO;
    [self presentViewController:picker animated:YES completion:nil];
}

// Copy beside the destination first so a failed copy leaves the current import intact.
- (BOOL)installImportFromURL:(NSURL *)sourceURL atPath:(NSString *)destinationPath error:(NSError **)error {
    NSFileManager *fm = NSFileManager.defaultManager;
    NSString *parent = destinationPath.stringByDeletingLastPathComponent;
    NSString *token = NSUUID.UUID.UUIDString;
    NSString *stagedPath = [parent stringByAppendingPathComponent:[@".fnv-import-stage-" stringByAppendingString:token]];
    NSString *backupPath = [parent stringByAppendingPathComponent:[@".fnv-import-backup-" stringByAppendingString:token]];
    NSURL *stagedURL = [NSURL fileURLWithPath:stagedPath];
    NSURL *destinationURL = [NSURL fileURLWithPath:destinationPath];

    if (![fm copyItemAtURL:sourceURL toURL:stagedURL error:error]) return NO;

    BOOL hadPrevious = [fm fileExistsAtPath:destinationPath];
    if (hadPrevious && ![fm moveItemAtPath:destinationPath toPath:backupPath error:error]) {
        [fm removeItemAtURL:stagedURL error:nil];
        return NO;
    }

    NSError *installError = nil;
    if (![fm moveItemAtURL:stagedURL toURL:destinationURL error:&installError]) {
        NSError *restoreError = nil;
        BOOL restored = !hadPrevious || [fm moveItemAtPath:backupPath toPath:destinationPath error:&restoreError];
        [fm removeItemAtURL:stagedURL error:nil];
        if (!restored) {
            if (error) *error = [NSError errorWithDomain:@"FNVImport" code:4 userInfo:@{
                NSLocalizedDescriptionKey: [NSString stringWithFormat:@"Import failed (%@), and restoring the previous import also failed (%@). The previous copy remains at %@.", installError.localizedDescription, restoreError.localizedDescription, backupPath]
            }];
        } else if (error) {
            *error = installError;
        }
        return NO;
    }

    if (hadPrevious && ![fm removeItemAtPath:backupPath error:nil]) {
        // The new import is installed successfully; stale backups are private and can be removed later.
    }
    return YES;
}

- (void)documentPickerWasCancelled:(UIDocumentPickerViewController *)controller {
    (void)controller; _pendingImport = 0;
}

- (void)documentPicker:(UIDocumentPickerViewController *)controller didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
    (void)controller;
    NSURL *source = urls.firstObject;
    NSInteger kind = _pendingImport; _pendingImport = 0;
    if (!source || kind == 0) return;

    BOOL scoped = [source startAccessingSecurityScopedResource];
    NSError *coordinationError = nil;
    __block NSError *copyError = nil;
    __block BOOL copied = NO;
    NSFileCoordinator *coordinator = [[NSFileCoordinator alloc] initWithFilePresenter:nil];
    [coordinator coordinateReadingItemAtURL:source options:0 error:&coordinationError byAccessor:^(NSURL *readURL) {
        NSFileManager *fm = NSFileManager.defaultManager;
        NSString *rootPath = GameInputDirectory();
        NSURL *root = [NSURL fileURLWithPath:rootPath isDirectory:YES];
        [fm createDirectoryAtURL:root withIntermediateDirectories:YES attributes:nil error:&copyError];

        NSString *destinationPath = kind == 1
            ? [rootPath stringByAppendingPathComponent:@"FalloutNV.exe"]
            : [rootPath stringByAppendingPathComponent:@"Data"];
        BOOL isDirectory = NO;
        BOOL sourceExists = [fm fileExistsAtPath:readURL.path isDirectory:&isDirectory];
        if (!copyError && kind == 1 && (!sourceExists || isDirectory || ![[readURL.lastPathComponent lowercaseString] isEqualToString:@"falloutnv.exe"]))
            copyError = [NSError errorWithDomain:@"FNVImport" code:1 userInfo:@{NSLocalizedDescriptionKey:@"Choose the decrypted FalloutNV.exe file (not a folder)."}];
        if (!copyError && kind == 1) {
            NSDictionary *attributes = [fm attributesOfItemAtPath:readURL.path error:&copyError];
            unsigned long long size = [attributes[NSFileSize] unsignedLongLongValue];
            if (!copyError && size != kSupportedGogExeSize) {
                copyError = [NSError errorWithDomain:@"FNVImport" code:5 userInfo:@{
                    NSLocalizedDescriptionKey:[NSString stringWithFormat:@"Unsupported FalloutNV.exe size (%llu bytes). The supported DRM-free GOG 1.4.0.525 executable is %llu bytes. Steam's executable is encrypted; its Data folder can still be imported.", size, kSupportedGogExeSize]
                }];
            }
        }
        if (!copyError && kind == 2 && (!sourceExists || !isDirectory))
            copyError = [NSError errorWithDomain:@"FNVImport" code:2 userInfo:@{NSLocalizedDescriptionKey:@"Choose the game's Data folder."}];
        if (!copyError && kind == 2) {
            NSArray *contents = [fm contentsOfDirectoryAtURL:readURL includingPropertiesForKeys:nil options:NSDirectoryEnumerationSkipsHiddenFiles error:&copyError];
            if (!copyError && contents.count == 0)
                copyError = [NSError errorWithDomain:@"FNVImport" code:3 userInfo:@{NSLocalizedDescriptionKey:@"The selected Data folder is empty."}];
        }
        if (!copyError) copied = [self installImportFromURL:readURL atPath:destinationPath error:&copyError];
    }];
    if (scoped) [source stopAccessingSecurityScopedResource];

    NSError *finalError = coordinationError ?: copyError;
    if (finalError || !copied) {
        NSString *message = finalError.localizedDescription ?: @"The selected item could not be copied.";
        UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Import failed" message:message preferredStyle:UIAlertControllerStyleAlert];
        [alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
        [self presentViewController:alert animated:YES completion:nil];
    } else {
        [self refreshImportStatus];
        NSString *message = kind == 1
            ? @"The decrypted FalloutNV.exe has been copied into this app's private GameInput folder."
            : @"The game Data folder has been copied into this app's private GameInput folder.";
        UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Import complete" message:message preferredStyle:UIAlertControllerStyleAlert];
        [alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
        [self presentViewController:alert animated:YES completion:nil];
    }
}

- (void)runChecks {
    NSArray<NSString *> *checks = @[
        [@"4 GiB guest address window: " stringByAppendingString:RunAddressSpaceTest()],
        RunThreadTest(), RunRuntimeMemoryTest(), RunMetalPresentationTest(), RunDocumentsTest()
    ];
    NSUInteger passed = 0;
    for (NSString *line in checks) if ([line containsString:@"PASS"]) passed++;
    _summary.text = [NSString stringWithFormat:@"%lu / %lu platform checks passed", (unsigned long)passed, (unsigned long)checks.count];
    _results.text = [checks componentsJoinedByString:@"\n\n"];
}
@end

@interface SmokeAppDelegate : UIResponder <UIApplicationDelegate>
@property(nonatomic, strong) UIWindow *window;
@end
@implementation SmokeAppDelegate
- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    (void)application; (void)launchOptions;
    self.window = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
    self.window.rootViewController = [[SmokeViewController alloc] init];
    [self.window makeKeyAndVisible]; return YES;
}
@end
int main(int argc, char *argv[]) {
    @autoreleasepool { return UIApplicationMain(argc, argv, nil, NSStringFromClass([SmokeAppDelegate class])); }
}
