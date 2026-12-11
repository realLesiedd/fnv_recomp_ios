#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import <Foundation/Foundation.h>
#import <sys/stat.h>
#import "FNVMetalView.h"
#import "ios_runtime.h"

extern void fnv_ios_platform_attach(FNVMetalView *view);

static NSString *DocumentsPath(void) {
    return NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
}

@interface FNVGameViewController : UIViewController <UIDocumentPickerDelegate>
@end

@implementation FNVGameViewController {
    FNVMetalView *_gameView;
    UILabel *_fpsLabel;
    UILabel *_statusLabel;
    UIButton *_startButton;
    UIButton *_stopButton;
    UIButton *_importExeButton;
    UIButton *_importDataButton;
    NSInteger _pendingImport; // 1 = executable, 2 = Data folder
    CADisplayLink *_displayLink;
    NSUInteger _lastFrameCount;
    CFTimeInterval _lastFPSUpdate;
}

- (UIButton *)button:(NSString *)title action:(SEL)action {
    UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
    [button setTitle:title forState:UIControlStateNormal];
    button.titleLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];
    button.backgroundColor = [UIColor colorWithRed:0.16 green:0.36 blue:0.59 alpha:0.94];
    [button setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    button.layer.cornerRadius = 8;
    [button addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    return button;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.blackColor;

    _gameView = [[FNVMetalView alloc] initWithFrame:CGRectMake(0, 0, 0, 0)];
    _gameView.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:_gameView];
    [NSLayoutConstraint activateConstraints:@[
        [_gameView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [_gameView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [_gameView.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [_gameView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor]
    ]];
    fnv_ios_platform_attach(_gameView);

    UIView *hud = [[UIView alloc] init];
    hud.translatesAutoresizingMaskIntoConstraints = NO;
    hud.backgroundColor = [UIColor colorWithWhite:0.02 alpha:0.78];
    hud.layer.cornerRadius = 9;
    [self.view addSubview:hud];
    [NSLayoutConstraint activateConstraints:@[
        [hud.leadingAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.leadingAnchor constant:12],
        [hud.trailingAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.trailingAnchor constant:-12],
        [hud.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor constant:10],
        [hud.heightAnchor constraintEqualToConstant:48]
    ]];

    _fpsLabel = [[UILabel alloc] init];
    _fpsLabel.translatesAutoresizingMaskIntoConstraints = NO;
    _fpsLabel.text = @"FPS: --";
    _fpsLabel.textColor = UIColor.whiteColor;
    _fpsLabel.font = [UIFont monospacedSystemFontOfSize:15 weight:UIFontWeightBold];
    [hud addSubview:_fpsLabel];
    _statusLabel = [[UILabel alloc] init];
    _statusLabel.translatesAutoresizingMaskIntoConstraints = NO;
    _statusLabel.textColor = UIColor.whiteColor;
    _statusLabel.font = [UIFont systemFontOfSize:13 weight:UIFontWeightMedium];
    _statusLabel.textAlignment = NSTextAlignmentRight;
    [hud addSubview:_statusLabel];
    [NSLayoutConstraint activateConstraints:@[
        [_fpsLabel.leadingAnchor constraintEqualToAnchor:hud.leadingAnchor constant:12],
        [_fpsLabel.centerYAnchor constraintEqualToAnchor:hud.centerYAnchor],
        [_statusLabel.leadingAnchor constraintGreaterThanOrEqualToAnchor:_fpsLabel.trailingAnchor constant:12],
        [_statusLabel.trailingAnchor constraintEqualToAnchor:hud.trailingAnchor constant:-12],
        [_statusLabel.centerYAnchor constraintEqualToAnchor:hud.centerYAnchor]
    ]];

    _startButton = [self button:@"Start New Vegas" action:@selector(startGame)];
    _startButton.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:_startButton];
    [NSLayoutConstraint activateConstraints:@[
        [_startButton.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        [_startButton.centerYAnchor constraintEqualToAnchor:self.view.centerYAnchor],
        [_startButton.widthAnchor constraintGreaterThanOrEqualToConstant:180],
        [_startButton.heightAnchor constraintEqualToConstant:48]
    ]];

    _stopButton = [self button:@"Stop runtime" action:@selector(stopGame)];
    _stopButton.translatesAutoresizingMaskIntoConstraints = NO;
    _stopButton.hidden = YES;
    [self.view addSubview:_stopButton];
    [NSLayoutConstraint activateConstraints:@[
        [_stopButton.trailingAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.trailingAnchor constant:-12],
        [_stopButton.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor constant:-12],
        [_stopButton.widthAnchor constraintEqualToConstant:132],
        [_stopButton.heightAnchor constraintEqualToConstant:42]
    ]];

    _importExeButton = [self button:@"Import FalloutNV.exe" action:@selector(importExecutable)];
    _importDataButton = [self button:@"Import Data folder" action:@selector(importDataFolder)];
    UIStackView *importButtons = [[UIStackView alloc] initWithArrangedSubviews:@[_importExeButton, _importDataButton]];
    importButtons.translatesAutoresizingMaskIntoConstraints = NO;
    importButtons.axis = UILayoutConstraintAxisHorizontal;
    importButtons.distribution = UIStackViewDistributionFillEqually;
    importButtons.spacing = 12;
    [self.view addSubview:importButtons];
    [NSLayoutConstraint activateConstraints:@[
        [importButtons.leadingAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.leadingAnchor constant:20],
        [importButtons.trailingAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.trailingAnchor constant:-20],
        [importButtons.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor constant:-12],
        [importButtons.heightAnchor constraintEqualToConstant:44]
    ]];

    [self refreshReadyState];
    _displayLink = [CADisplayLink displayLinkWithTarget:self selector:@selector(updateHUD:)];
    _displayLink.preferredFramesPerSecond = 2;
    [_displayLink addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];
}

- (void)dealloc {
    [_displayLink invalidate];
}

- (void)refreshReadyState {
    NSString *gameDir = [DocumentsPath() stringByAppendingPathComponent:@"GameInput"];
    NSString *exe = [gameDir stringByAppendingPathComponent:@"FalloutNV.exe"];
    NSString *data = [gameDir stringByAppendingPathComponent:@"Data"];
    struct stat st;
    BOOL hasExe = stat(exe.fileSystemRepresentation, &st) == 0 && S_ISREG(st.st_mode) && st.st_size == 16084808;
    BOOL hasData = stat(data.fileSystemRepresentation, &st) == 0 && S_ISDIR(st.st_mode);
    _startButton.enabled = hasExe && hasData;
    if (hasExe && hasData) _statusLabel.text = @"Game files ready · local only";
    else if (!hasExe && !hasData) _statusLabel.text = @"Import the GOG EXE and Data folder below";
    else if (!hasExe) _statusLabel.text = @"EXE missing · import FalloutNV.exe below";
    else _statusLabel.text = @"Data missing · import the Data folder below";
}

- (void)importExecutable {
    _pendingImport = 1;
    // Files does not consistently classify Windows .exe files as public.item.
    // Give the picker an extension-backed dynamic type so the executable is
    // selectable even when its provider has no registered EXE UTI.
    UTType *exeType = [UTType typeWithFilenameExtension:@"exe" conformingToType:UTType.data];
    NSArray<UTType *> *types = exeType ? @[exeType] : @[UTType.data];
    UIDocumentPickerViewController *picker = [[UIDocumentPickerViewController alloc]
        initForOpeningContentTypes:types asCopy:YES];
    picker.delegate = self;
    picker.allowsMultipleSelection = NO;
    picker.shouldShowFileExtensions = YES;
    [self presentViewController:picker animated:YES completion:nil];
}

- (void)importDataFolder {
    _pendingImport = 2;
    UIDocumentPickerViewController *picker = [[UIDocumentPickerViewController alloc]
        initForOpeningContentTypes:@[[UTType typeWithIdentifier:@"public.folder"]] asCopy:NO];
    picker.delegate = self;
    picker.allowsMultipleSelection = NO;
    [self presentViewController:picker animated:YES completion:nil];
}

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
        if (error) {
            *error = restored ? installError : [NSError errorWithDomain:@"FNVImport" code:4 userInfo:@{
                NSLocalizedDescriptionKey: [NSString stringWithFormat:@"Import failed (%@); the previous import could not be restored (%@) and remains at %@.", installError.localizedDescription, restoreError.localizedDescription, backupPath]
            }];
        }
        return NO;
    }
    if (hadPrevious) [fm removeItemAtPath:backupPath error:nil];
    return YES;
}

- (void)documentPickerWasCancelled:(UIDocumentPickerViewController *)controller {
    (void)controller;
    _pendingImport = 0;
}

- (void)documentPicker:(UIDocumentPickerViewController *)controller didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
    (void)controller;
    NSURL *source = urls.firstObject;
    NSInteger kind = _pendingImport;
    _pendingImport = 0;
    if (!source || kind == 0) return;

    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
        BOOL scoped = [source startAccessingSecurityScopedResource];
        NSFileCoordinator *coordinator = [[NSFileCoordinator alloc] initWithFilePresenter:nil];
        __block NSError *copyError = nil;
        __block BOOL copied = NO;
        [coordinator coordinateReadingItemAtURL:source options:0 error:&copyError byAccessor:^(NSURL *readURL) {
            NSFileManager *fm = NSFileManager.defaultManager;
            BOOL isDirectory = NO;
            BOOL exists = [fm fileExistsAtPath:readURL.path isDirectory:&isDirectory];
            if (!copyError && kind == 1 && (!exists || isDirectory || ![[readURL.lastPathComponent lowercaseString] isEqualToString:@"falloutnv.exe"]))
                copyError = [NSError errorWithDomain:@"FNVImport" code:1 userInfo:@{NSLocalizedDescriptionKey:@"Choose the decrypted FalloutNV.exe file, not a folder."}];
            if (!copyError && kind == 1) {
                NSDictionary *attributes = [fm attributesOfItemAtPath:readURL.path error:&copyError];
                unsigned long long size = [attributes[NSFileSize] unsignedLongLongValue];
                if (!copyError && size != 16084808ULL)
                    copyError = [NSError errorWithDomain:@"FNVImport" code:2 userInfo:@{NSLocalizedDescriptionKey:@"Unsupported EXE. Select the DRM-free GOG FalloutNV.exe version 1.4.0.525 (16,084,808 bytes)."}];
            }
            if (!copyError && kind == 2 && (!exists || !isDirectory))
                copyError = [NSError errorWithDomain:@"FNVImport" code:3 userInfo:@{NSLocalizedDescriptionKey:@"Choose the game's Data folder."}];
            if (!copyError && kind == 2) {
                NSArray *contents = [fm contentsOfDirectoryAtURL:readURL includingPropertiesForKeys:nil options:NSDirectoryEnumerationSkipsHiddenFiles error:&copyError];
                if (!copyError && contents.count == 0)
                    copyError = [NSError errorWithDomain:@"FNVImport" code:4 userInfo:@{NSLocalizedDescriptionKey:@"The selected Data folder is empty."}];
            }
            NSString *documents = DocumentsPath();
            NSString *rootPath = [documents stringByAppendingPathComponent:@"GameInput"];
            if (!copyError) [fm createDirectoryAtPath:rootPath withIntermediateDirectories:YES attributes:nil error:&copyError];
            NSString *destinationPath = [rootPath stringByAppendingPathComponent:(kind == 1 ? @"FalloutNV.exe" : @"Data")];
            if (!copyError) copied = [self installImportFromURL:readURL atPath:destinationPath error:&copyError];
        }];
        if (scoped) [source stopAccessingSecurityScopedResource];

        dispatch_async(dispatch_get_main_queue(), ^{
            if (!copied || copyError) {
                NSString *message = copyError.localizedDescription ?: @"The selected item could not be copied.";
                UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Import failed" message:message preferredStyle:UIAlertControllerStyleAlert];
                [alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
                [self presentViewController:alert animated:YES completion:nil];
                return;
            }
            [self refreshReadyState];
            NSString *message = kind == 1 ? @"FalloutNV.exe was copied into this app's private storage." : @"The Data folder was copied into this app's private storage.";
            UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Import complete" message:message preferredStyle:UIAlertControllerStyleAlert];
            [alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
            [self presentViewController:alert animated:YES completion:nil];
        });
    });
}

- (void)startGame {
    NSString *documents = DocumentsPath();
    NSString *gameDir = [documents stringByAppendingPathComponent:@"GameInput"];
    NSString *userDir = [documents stringByAppendingPathComponent:@"GameUser"];
    NSError *error = nil;
    if (![NSFileManager.defaultManager createDirectoryAtPath:userDir withIntermediateDirectories:YES attributes:nil error:&error]) {
        _statusLabel.text = error.localizedDescription ?: @"Could not create the game user folder";
        return;
    }
    int result = fnv_ios_runtime_start(gameDir.fileSystemRepresentation, userDir.fileSystemRepresentation);
    if (result != 0) {
        _statusLabel.text = [NSString stringWithFormat:@"Runtime start failed (%d)", result];
        return;
    }
    _startButton.hidden = YES;
    _stopButton.hidden = NO;
    _importExeButton.hidden = YES;
    _importDataButton.hidden = YES;
    _statusLabel.text = @"Starting runtime…";
}

- (void)stopGame {
    fnv_ios_runtime_request_stop();
    _statusLabel.text = @"Stop requested…";
}

- (void)updateHUD:(CADisplayLink *)link {
    NSUInteger frames = _gameView.presentedFrameCount;
    if (_lastFPSUpdate > 0) {
        CFTimeInterval elapsed = link.timestamp - _lastFPSUpdate;
        double fps = elapsed > 0 ? (double)(frames - _lastFrameCount) / elapsed : 0;
        _fpsLabel.text = [NSString stringWithFormat:@"FPS: %.1f", fps];
    }
    _lastFrameCount = frames;
    _lastFPSUpdate = link.timestamp;

    int state = fnv_ios_runtime_state();
    if (state == FNV_IOS_RUNTIME_RUNNING && frames > 0) _statusLabel.text = @"Game frames presented";
    else if (state == FNV_IOS_RUNTIME_STOPPED) {
        _statusLabel.text = [NSString stringWithFormat:@"Runtime stopped (%d) · see GameUser/fnv.log", fnv_ios_runtime_exit_code()];
        _stopButton.hidden = YES;
        _startButton.hidden = NO;
        _importExeButton.hidden = NO;
        _importDataButton.hidden = NO;
        _startButton.enabled = NO; // the runtime is intentionally one-shot per app launch
    }
}
@end

@interface FNVGameAppDelegate : UIResponder <UIApplicationDelegate>
@property(nonatomic, strong) UIWindow *window;
@end

@implementation FNVGameAppDelegate
- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    (void)application; (void)launchOptions;
    self.window = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
    self.window.rootViewController = [[FNVGameViewController alloc] init];
    [self.window makeKeyAndVisible];
    return YES;
}
@end

int main(int argc, char *argv[]) {
    @autoreleasepool {
        return UIApplicationMain(argc, argv, nil, NSStringFromClass([FNVGameAppDelegate class]));
    }
}
