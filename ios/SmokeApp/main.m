#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>
#import <pthread.h>
#import <sys/mman.h>
#import <sys/stat.h>
#import <fcntl.h>
#import <unistd.h>
#import <stdint.h>
#import <errno.h>
#import <string.h>
#import "FNVMetalView.h"

@interface SmokeViewController : UIViewController
@end

extern void fnv_ios_platform_attach(FNVMetalView *view);
extern int fnv_ios_run_present_test(void);

static NSString *RunAddressSpaceTest(void) {
    const size_t windowSize = (size_t)1ull << 32;
    const size_t pageSize = (size_t)sysconf(_SC_PAGESIZE);
    void *window = mmap(NULL, windowSize, PROT_NONE, MAP_PRIVATE | MAP_ANON, -1, 0);
    if (window == MAP_FAILED) {
        return [NSString stringWithFormat:@"FAIL — mmap(4 GiB): %s", strerror(errno)];
    }

    BOOL committed = mprotect(window, pageSize, PROT_READ | PROT_WRITE) == 0;
    BOOL roundTrip = NO;
    if (committed) {
        volatile uint32_t *word = (volatile uint32_t *)window;
        *word = 0x46564E31u;
        roundTrip = *word == 0x46564E31u;
    }

    BOOL replaced = NO;
    if (committed && roundTrip) {
        void *p = mmap(window, pageSize, PROT_NONE, MAP_PRIVATE | MAP_ANON | MAP_FIXED, -1, 0);
        replaced = p == window;
    }

    munmap(window, windowSize);
    if (!committed) return @"FAIL — mprotect could not commit a page in the 4 GiB reservation";
    if (!roundTrip) return @"FAIL — memory write/read check failed";
    if (!replaced) return @"FAIL — MAP_FIXED page replacement failed";
    return @"PASS — reserved 4 GiB, committed a page, verified memory, and replaced the page";
}

static void *SmokeThread(void *context) { return context; }

static NSString *RunThreadTest(void) {
    pthread_t thread;
    void *expected = (void *)0xF00D;
    void *actual = NULL;
    int created = pthread_create(&thread, NULL, SmokeThread, expected);
    if (created != 0) return [NSString stringWithFormat:@"FAIL — pthread_create: %d", created];
    int joined = pthread_join(thread, &actual);
    if (joined != 0 || actual != expected) return @"FAIL — pthread join/result mismatch";
    return @"PASS — pthread create/join";
}

extern int fnv_runtime_vm_smoke(void);

static NSString *RunRuntimeMemoryTest(void) {
    int result = fnv_runtime_vm_smoke();
    if (result == 0) return @"PASS — production mem.c reserved 4 GiB, committed, queried, and released guest memory";
    return [NSString stringWithFormat:@"FAIL — production mem.c test code %d", result];
}

static NSString *RunMetalPresentationTest(void) {
    if (fnv_ios_run_present_test()) {
        return @"PASS — FNV platform layer uploaded BGRA frames and presented them through native Metal";
    }
    return @"FAIL — CAMetalLayer presentation failed";
}

static NSString *RunDocumentsTest(void) {
    NSString *docs = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
    if (docs.length == 0) return @"FAIL — Documents directory unavailable";
    NSString *path = [docs stringByAppendingPathComponent:@"fnv-ios-smoke.txt"];
    NSString *payload = @"FNV iOS sandbox write/read OK";
    NSError *error = nil;
    if (![payload writeToFile:path atomically:YES encoding:NSUTF8StringEncoding error:&error]) {
        return [NSString stringWithFormat:@"FAIL — %@", error.localizedDescription ?: @"write failed"];
    }
    NSString *readback = [NSString stringWithContentsOfFile:path encoding:NSUTF8StringEncoding error:&error];
    if (![readback isEqualToString:payload]) return @"FAIL — Documents readback mismatch";
    return @"PASS — Documents write/read";
}

@implementation SmokeViewController {
    UITextView *_results;
    UILabel *_summary;
    FNVMetalView *_metalView;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor colorWithRed:0.055 green:0.075 blue:0.105 alpha:1.0];

    UILabel *title = [[UILabel alloc] init];
    title.text = @"Fallout: New Vegas — iOS bring-up";
    title.textColor = UIColor.whiteColor;
    title.font = [UIFont systemFontOfSize:25 weight:UIFontWeightBold];
    title.numberOfLines = 2;

    UILabel *subtitle = [[UILabel alloc] init];
    subtitle.text = [NSString stringWithFormat:@"ARM64 + native Metal platform test · %@",
                     NSProcessInfo.processInfo.operatingSystemVersionString];
    subtitle.textColor = [UIColor colorWithWhite:0.78 alpha:1.0];
    subtitle.font = [UIFont systemFontOfSize:14];

    _metalView = [[FNVMetalView alloc] initWithFrame:CGRectMake(0, 0, 0, 0)];
    _metalView.layer.cornerRadius = 10;
    _metalView.layer.masksToBounds = YES;

    _summary = [[UILabel alloc] init];
    _summary.textColor = UIColor.whiteColor;
    _summary.font = [UIFont systemFontOfSize:16 weight:UIFontWeightSemibold];

    _results = [[UITextView alloc] init];
    _results.editable = NO;
    _results.selectable = YES;
    _results.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.07];
    _results.textColor = [UIColor colorWithWhite:0.94 alpha:1.0];
    _results.font = [UIFont monospacedSystemFontOfSize:15 weight:UIFontWeightRegular];
    _results.layer.cornerRadius = 12;
    _results.textContainerInset = UIEdgeInsetsMake(14, 14, 14, 14);

    UIButton *run = [UIButton buttonWithType:UIButtonTypeSystem];
    [run setTitle:@"Run checks again" forState:UIControlStateNormal];
    run.titleLabel.font = [UIFont systemFontOfSize:16 weight:UIFontWeightSemibold];
    run.backgroundColor = [UIColor colorWithRed:0.20 green:0.43 blue:0.68 alpha:1.0];
    [run setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    run.layer.cornerRadius = 10;
    [run addTarget:self action:@selector(runChecks) forControlEvents:UIControlEventTouchUpInside];

    UILabel *note = [[UILabel alloc] init];
    note.text = @"This is an engineering test app, not the game. The translated Fallout code and your game files are not included. The next gate is connecting the D3D9 software renderer to this Metal presentation path and linking your locally generated game code.";
    note.textColor = [UIColor colorWithWhite:0.68 alpha:1.0];
    note.font = [UIFont systemFontOfSize:12];
    note.numberOfLines = 0;

    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[title, subtitle, _metalView, _summary, _results, run, note]];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 12;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:stack];

    [NSLayoutConstraint activateConstraints:@[
        [stack.leadingAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.leadingAnchor constant:28],
        [stack.trailingAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.trailingAnchor constant:-28],
        [stack.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor constant:20],
        [stack.bottomAnchor constraintLessThanOrEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor constant:-18],
        [_metalView.heightAnchor constraintEqualToConstant:124],
        [_results.heightAnchor constraintGreaterThanOrEqualToConstant:150],
        [run.heightAnchor constraintEqualToConstant:46]
    ]];

    fnv_ios_platform_attach(_metalView);
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    [self runChecks];
}

- (void)runChecks {
    NSArray<NSString *> *checks = @[
        [@"4 GiB guest address window: " stringByAppendingString:RunAddressSpaceTest()],
        RunThreadTest(),
        RunRuntimeMemoryTest(),
        RunMetalPresentationTest(),
        RunDocumentsTest()
    ];
    NSUInteger passed = 0;
    for (NSString *line in checks) if ([line containsString:@"PASS"]) passed++;
    _summary.text = [NSString stringWithFormat:@"%lu / %lu platform checks passed",
                     (unsigned long)passed, (unsigned long)checks.count];
    _results.text = [checks componentsJoinedByString:@"\n\n"];
}

@end

@interface SmokeAppDelegate : UIResponder <UIApplicationDelegate>
@property(nonatomic, strong) UIWindow *window;
@end

@implementation SmokeAppDelegate
- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    (void)application;
    (void)launchOptions;
    self.window = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
    self.window.rootViewController = [[SmokeViewController alloc] init];
    [self.window makeKeyAndVisible];
    return YES;
}
@end

int main(int argc, char *argv[]) {
    @autoreleasepool {
        return UIApplicationMain(argc, argv, nil, NSStringFromClass([SmokeAppDelegate class]));
    }
}
