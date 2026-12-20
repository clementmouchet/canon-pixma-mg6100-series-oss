#import <Foundation/Foundation.h>
#import "../localization/messages.h"
#import <IOKit/IOKitLib.h>
#import <IOKit/usb/USBSpec.h>
#import <arpa/inet.h>
#import <dns_sd.h>
#import <os/log.h>
#import <signal.h>
#import <unistd.h>

@class ScannerService;

@interface BonjourScanner : NSObject
@property(nonatomic, weak) ScannerService *service;
@property(nonatomic) DNSServiceRef resolution;
@property(nonatomic) DNSServiceRef addressQuery;
@property(nonatomic) NSMutableSet<NSString *> *addresses;
@end

@interface ScannerService : NSObject {
    DNSServiceRef _browse;
    IONotificationPortRef _usbNotifications;
    io_iterator_t _usbArrivals;
    io_iterator_t _usbDepartures;
}
@property(nonatomic, readonly) NSString *driverDirectory;
@property(nonatomic, readonly) uint16_t port;
@property(nonatomic) NSMutableDictionary<NSString *, BonjourScanner *> *scanners;
@property(nonatomic) NSString *configDirectory;
@property(nonatomic) NSString *currentConfiguration;
@property(nonatomic) NSTask *bridge;
@property(nonatomic) BOOL updateScheduled;
@property(nonatomic) BOOL usbChanged;
@property(nonatomic) BOOL stopping;
- (instancetype)initWithDriverDirectory:(NSString *)directory port:(uint16_t)port;
- (void)browseForScanners;
- (void)retryBrowse:(DNSServiceErrorType)error;
- (void)scheduleRefresh;
- (void)stop;
@end

@implementation BonjourScanner
- (instancetype)init {
    if ((self = [super init])) {
        _addresses = [NSMutableSet set];
    }
    return self;
}

- (void)dealloc {
    if (_addressQuery) DNSServiceRefDeallocate(_addressQuery);
    if (_resolution) DNSServiceRefDeallocate(_resolution);
}
@end

static BOOL configureQuery(DNSServiceRef request, DNSServiceErrorType error) {
    if (error == kDNSServiceErr_NoError) {
        error = DNSServiceSetDispatchQueue(request, dispatch_get_main_queue());
    }
    if (error != kDNSServiceErr_NoError) {
        if (request) DNSServiceRefDeallocate(request);
        return NO;
    }
    return YES;
}

static void addressChanged(DNSServiceRef request, DNSServiceFlags flags, uint32_t interfaceIndex,
                           DNSServiceErrorType error, const char *host, const struct sockaddr *address,
                           uint32_t ttl, void *context) {
    BonjourScanner *scanner = (__bridge BonjourScanner *)context;
    if (error != kDNSServiceErr_NoError || !address || address->sa_family != AF_INET) return;

    char ipv4[INET_ADDRSTRLEN];
    const struct sockaddr_in *internetAddress = (const struct sockaddr_in *)address;
    if (!inet_ntop(AF_INET, &internetAddress->sin_addr, ipv4, sizeof(ipv4))) return;
    NSString *addressString = @(ipv4);
    if (flags & kDNSServiceFlagsAdd) {
        [scanner.addresses addObject:addressString];
    } else {
        [scanner.addresses removeObject:addressString];
    }
    [scanner.service scheduleRefresh];
}

static NSString *txtValue(uint16_t length, const unsigned char *record, const char *key) {
    uint8_t size = 0;
    const void *value = TXTRecordGetValuePtr(length, record, key, &size);
    if (!value || !size) return nil;
    return [[NSString alloc] initWithBytes:value length:size encoding:NSUTF8StringEncoding];
}

static void scannerResolved(DNSServiceRef request, DNSServiceFlags flags, uint32_t interfaceIndex,
                            DNSServiceErrorType error, const char *name, const char *host, uint16_t port,
                            uint16_t length, const unsigned char *record, void *context) {
    if (error != kDNSServiceErr_NoError || ntohs(port) != 8612) return;
    NSString *manufacturer = txtValue(length, record, "mfg").lowercaseString;
    NSString *model = [txtValue(length, record, "mdl").lowercaseString
        stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (![manufacturer isEqualToString:@"canon"] || !model ||
        [model rangeOfString:@"^(canon )?(pixma |pixus )?mg61[01234578]0( series)?$"
                     options:NSRegularExpressionSearch].location == NSNotFound) return;

    BonjourScanner *scanner = (__bridge BonjourScanner *)context;
    if (scanner.addressQuery) DNSServiceRefDeallocate(scanner.addressQuery);
    scanner.addressQuery = NULL;
    [scanner.addresses removeAllObjects];
    DNSServiceRef query = NULL;
    error = DNSServiceGetAddrInfo(&query, 0, interfaceIndex, kDNSServiceProtocol_IPv4,
                                  host, addressChanged, context);
    if (configureQuery(query, error)) scanner.addressQuery = query;
    [scanner.service scheduleRefresh];
}

static void scannerDiscovered(DNSServiceRef request, DNSServiceFlags flags, uint32_t interfaceIndex,
                              DNSServiceErrorType error, const char *name, const char *type,
                              const char *domain, void *context) {
    ScannerService *service = (__bridge ScannerService *)context;
    if (error != kDNSServiceErr_NoError) {
        [service retryBrowse:error];
        return;
    }

    NSString *key = [NSString stringWithFormat:@"%u:%s.%s.%s", interfaceIndex, name, type, domain];
    if (!(flags & kDNSServiceFlagsAdd)) {
        [service.scanners removeObjectForKey:key];
        [service scheduleRefresh];
        return;
    }
    if (service.scanners[key]) return;

    BonjourScanner *scanner = [BonjourScanner new];
    scanner.service = service;
    DNSServiceRef resolution = NULL;
    error = DNSServiceResolve(&resolution, 0, interfaceIndex, name, type, domain, scannerResolved,
                              (__bridge void *)scanner);
    if (configureQuery(resolution, error)) {
        scanner.resolution = resolution;
        service.scanners[key] = scanner;
    }
}

static BOOL drainUSBNotifications(io_iterator_t iterator) {
    BOOL changed = NO;
    for (io_service_t device = IOIteratorNext(iterator); device; device = IOIteratorNext(iterator)) {
        IOObjectRelease(device);
        changed = YES;
    }
    return changed;
}

static void usbChanged(void *context, io_iterator_t iterator) {
    ScannerService *service = (__bridge ScannerService *)context;
    if (drainUSBNotifications(iterator)) {
        service.usbChanged = YES;
        [service scheduleRefresh];
    }
}

static CFMutableDictionaryRef usbMatch(void) {
    NSDictionary *ids = @{@kUSBVendorID: @0x04a9, @kUSBProductID: @0x174a};
    CFMutableDictionaryRef matching = IOServiceMatching("IOUSBHostDevice");
    if (matching) CFDictionarySetValue(matching, CFSTR(kIOPropertyMatchKey), (__bridge CFDictionaryRef)ids);
    return matching;
}

static BOOL bridgeListening(uint16_t port) {
    int sock = socket(AF_INET, SOCK_STREAM, 0);
    if (sock < 0) return NO;
    struct sockaddr_in address = {.sin_family = AF_INET, .sin_port = htons(port),
                                  .sin_addr.s_addr = htonl(INADDR_LOOPBACK)};
    BOOL listening = connect(sock, (struct sockaddr *)&address, sizeof(address)) == 0;
    close(sock);
    return listening;
}

@implementation ScannerService
- (instancetype)initWithDriverDirectory:(NSString *)directory port:(uint16_t)port {
    if ((self = [super init])) {
        _driverDirectory = [directory copy];
        _port = port;
        _scanners = [NSMutableDictionary dictionary];
        char path[] = "/private/tmp/io.github.clementmouchet.mg6100series-oss.driver.scanner.XXXXXX";
        if (!mkdtemp(path)) return nil;
        _configDirectory = @(path);

        NSError *error = nil;
        NSString *dll = [_configDirectory stringByAppendingPathComponent:@"dll.conf"];
        if (![@"pixma\n" writeToFile:dll atomically:YES encoding:NSUTF8StringEncoding error:&error]) {
            os_log_error(OS_LOG_DEFAULT, "MG6100 series could not write backend configuration: %{public}@", error);
            [NSFileManager.defaultManager removeItemAtPath:_configDirectory error:nil];
            return nil;
        }
    }
    return self;
}

- (void)watchUSB {
    _usbNotifications = IONotificationPortCreate(kIOMainPortDefault);
    if (!_usbNotifications) return;
    IONotificationPortSetDispatchQueue(_usbNotifications, dispatch_get_main_queue());
    if (IOServiceAddMatchingNotification(_usbNotifications, kIOFirstMatchNotification, usbMatch(),
                                         usbChanged, (__bridge void *)self, &_usbArrivals) == KERN_SUCCESS) {
        drainUSBNotifications(_usbArrivals);
    }
    if (IOServiceAddMatchingNotification(_usbNotifications, kIOTerminatedNotification, usbMatch(),
                                         usbChanged, (__bridge void *)self, &_usbDepartures) == KERN_SUCCESS) {
        drainUSBNotifications(_usbDepartures);
    }
}

- (void)browseForScanners {
    if (self.stopping) return;
    DNSServiceErrorType error = DNSServiceBrowse(&_browse, 0, kDNSServiceInterfaceIndexAny,
                                               "_scanner._tcp", "local.", scannerDiscovered,
                                               (__bridge void *)self);
    if (error == kDNSServiceErr_NoError) {
        error = DNSServiceSetDispatchQueue(_browse, dispatch_get_main_queue());
    }
    if (error != kDNSServiceErr_NoError) [self retryBrowse:error];
}

- (void)retryBrowse:(DNSServiceErrorType)error {
    if (_browse) DNSServiceRefDeallocate(_browse);
    _browse = NULL;
    [self.scanners removeAllObjects];
    [self scheduleRefresh];
    os_log_error(OS_LOG_DEFAULT, "MG6100 series Bonjour scanner discovery error %d", error);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 15 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
        [self browseForScanners];
    });
}

- (void)startBridge {
    NSString *share = [self.driverDirectory stringByAppendingPathComponent:@"share/airsane"];
    NSString *program = [self.driverDirectory stringByAppendingPathComponent:@"bin/airsaned"];
    NSTask *task = [NSTask new];
    task.executableURL = [NSURL fileURLWithPath:program];
    task.arguments = @[@"--interface=lo0", @"--web-interface=false", @"--hotplug=false",
                       @"--network-hotplug=false", @"--compatible-path=false",
                       @"--announce-base-url=http://127.0.0.1:%p",
                       [NSString stringWithFormat:@"--listen-port=%u", self.port],
                       [@"--options-file=" stringByAppendingString:[share stringByAppendingPathComponent:@"options.conf"]],
                       [@"--ignore-list=" stringByAppendingString:[share stringByAppendingPathComponent:@"ignore.conf"]],
                       [@"--access-file=" stringByAppendingString:[share stringByAppendingPathComponent:@"access.conf"]]];
    NSMutableDictionary *environment = NSProcessInfo.processInfo.environment.mutableCopy;
    environment[@"SANE_CONFIG_DIR"] = self.configDirectory;
    environment[@"LC_ALL"] = @"C";
    task.environment = environment;
    task.terminationHandler = ^(NSTask *terminated) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [self cleanUpAndExit:self.stopping ? EXIT_SUCCESS : EXIT_FAILURE];
        });
    };
    NSError *error = nil;
    if (![task launchAndReturnError:&error]) {
        os_log_error(OS_LOG_DEFAULT, "MG6100 series could not start the scanner engine: %{public}@", error);
        [self cleanUpAndExit:EXIT_FAILURE];
    }
    self.bridge = task;
}

- (void)refresh {
    NSMutableSet<NSString *> *addresses = [NSMutableSet set];
    for (BonjourScanner *scanner in self.scanners.objectEnumerator) [addresses unionSet:scanner.addresses];
    NSMutableString *configuration = [@"auto_detection=no\n" mutableCopy];
    for (NSString *address in [addresses.allObjects sortedArrayUsingSelector:@selector(compare:)]) {
        [configuration appendFormat:@"bjnp://%@:8612\n", address];
    }
    BOOL networkChanged = ![configuration isEqualToString:self.currentConfiguration];
    if (!networkChanged && !self.usbChanged) return;

    // AirSane applies SIGHUP when its HTTP listener is running. A second change
    // arriving during enumeration waits for that listener to return.
    if (self.bridge && !bridgeListening(self.port)) {
        [self scheduleRefresh];
        return;
    }
    if (networkChanged) {
        NSString *pixma = [self.configDirectory stringByAppendingPathComponent:@"pixma.conf"];
        NSError *error = nil;
        if (![configuration writeToFile:pixma atomically:YES encoding:NSUTF8StringEncoding error:&error]) {
            os_log_error(OS_LOG_DEFAULT, "MG6100 series could not write device configuration: %{public}@", error);
            [self scheduleRefresh];
            return;
        }
        self.currentConfiguration = configuration;
    }
    self.usbChanged = NO;
    if (self.bridge) {
        kill(self.bridge.processIdentifier, SIGHUP);
    } else {
        [self startBridge];
    }
}

- (void)scheduleRefresh {
    if (self.updateScheduled || self.stopping) return;
    self.updateScheduled = YES;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 2 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
        self.updateScheduled = NO;
        if (!self.stopping) [self refresh];
    });
}

- (void)start {
    [self watchUSB];
    [self browseForScanners];
    [self scheduleRefresh];
}

- (void)stop {
    if (self.stopping) return;
    self.stopping = YES;
    if (!self.bridge.running) [self cleanUpAndExit:EXIT_SUCCESS];
    [self.bridge terminate];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 8 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
        if (self.bridge.running) kill(self.bridge.processIdentifier, SIGKILL);
    });
}

- (void)cleanUpAndExit:(int)status {
    [NSFileManager.defaultManager removeItemAtPath:self.configDirectory error:nil];
    exit(status);
}
@end

int main(int argc, char **argv) {
    @autoreleasepool {
        NSString *directory = argc > 1 ? @(argv[1]) : @"/Library/Printers/CanonMG6100Series";
        NSInteger port = argc > 2 ? [@(argv[2]) integerValue] : 18652;
        if (argc > 3 || !directory.isAbsolutePath || port < 1024 || port > UINT16_MAX) {
            fprintf(stderr, "%s\n", MGMessage(@"ServiceHelp").UTF8String);
            return [directory isEqualToString:@"--help"] ? EXIT_SUCCESS : EXIT_FAILURE;
        }
        ScannerService *service = [[ScannerService alloc] initWithDriverDirectory:directory port:(uint16_t)port];
        if (!service) return EXIT_FAILURE;

        signal(SIGINT, SIG_IGN);
        signal(SIGTERM, SIG_IGN);
        dispatch_source_t interrupt = dispatch_source_create(DISPATCH_SOURCE_TYPE_SIGNAL, SIGINT, 0,
                                                            dispatch_get_main_queue());
        dispatch_source_t terminate = dispatch_source_create(DISPATCH_SOURCE_TYPE_SIGNAL, SIGTERM, 0,
                                                            dispatch_get_main_queue());
        dispatch_source_set_event_handler(interrupt, ^{ [service stop]; });
        dispatch_source_set_event_handler(terminate, ^{ [service stop]; });
        dispatch_activate(interrupt);
        dispatch_activate(terminate);
        [service start];
        dispatch_main();
    }
}
