#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <sys/stat.h>
#import "FNVMetalView.h"
#import "ios_runtime.h"

extern void fnv_ios_platform_attach(FNVMetalView *view);

static NSString *DocumentsPath(void) {
    return NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
}

@interface FNVGameViewController : UIViewController
@end

@implementation FNVGameViewController {
    FNVMetalView *_gameView;
    UILabel *_fpsLabel;
    UILabel *_statusLabel;
    UIButton *_startButton;
    UIButton *_stopButton;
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
    _statusLabel.text = hasExe && hasData ? @"Game files ready · local only" : @"Import supported GOG EXE and Data first";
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
