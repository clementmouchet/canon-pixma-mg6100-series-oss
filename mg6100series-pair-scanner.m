#import <Foundation/Foundation.h>
#import <arpa/inet.h>
#import <cups/cups.h>
#import <dns_sd.h>
#import <net/if.h>
#import <netdb.h>
#import <poll.h>
#import <sys/stat.h>
#import <time.h>

static NSString *const ScannerModule = @"/System/Library/Image Capture/Devices/AirScanScanner.app";
static NSString *const RasterFilter = @"/Library/Printers/CanonMG6100Series/bin/rastertogutenprint.5.3";
static NSString *const SuppliesFilter = @"/Library/Printers/CanonMG6100Series/bin/mg6100series-ink-levels";
static NSString *const LegacyRasterFilter = @"/Library/Printers/CanonMG6150/bin/rastertogutenprint.5.3";
static NSString *const LegacySuppliesFilter = @"/Library/Printers/CanonMG6150/bin/mg6150-ink-levels";
static NSString *const PrinterIcon = @"/Library/Printers/CanonMG6100Series/share/icons/Canon-MG6100-Series.icns";
static NSString *const DriverProfile = @"/Library/Printers/CanonMG6100Series/Canon-MG6100-Series-OSS.ppd";
static NSString *const CUPSQueuePPDs = @"/etc/cups/ppd";

@interface ScannerMatch : NSObject
@property(nonatomic, copy) NSURLComponents *printerURI;
@property(nonatomic, copy) NSString *uuid;
@property(nonatomic, copy) NSString *resolvedPrinterHost;
@property(nonatomic) uint32_t loopback;
@property(nonatomic) BOOL usb;
@end

@implementation ScannerMatch
@end

static void report(NSString *message) {
    fprintf(stderr, "mg6100series-pair-scanner: %s\n", message.UTF8String);
}

static NSString *normalizedHost(NSString *host) {
    NSString *name = host.lowercaseString;
    return [name hasSuffix:@"."] ? [name substringToIndex:name.length - 1] : name;
}

static NSSet<NSString *> *ipv4Addresses(NSString *host) {
    struct addrinfo hints = {.ai_family = AF_INET, .ai_socktype = SOCK_STREAM};
    struct addrinfo *addresses = NULL;
    if (!host.length || getaddrinfo(host.UTF8String, NULL, &hints, &addresses) != 0) return nil;

    NSMutableSet<NSString *> *result = [NSMutableSet set];
    for (struct addrinfo *entry = addresses; entry; entry = entry->ai_next) {
        const struct sockaddr_in *address = (const struct sockaddr_in *)entry->ai_addr;
        char buffer[INET_ADDRSTRLEN];
        if (inet_ntop(AF_INET, &address->sin_addr, buffer, sizeof(buffer))) [result addObject:@(buffer)];
    }
    freeaddrinfo(addresses);
    return result;
}

static BOOL matchesDevice(ScannerMatch *match, NSString *device) {
    NSString *usbPrefix = @"pixma:04A9174A";
    NSString *wifiPrefix = @"pixma:MG6100_";
    if (match.usb) {
        NSString *serialPrefix = [usbPrefix stringByAppendingString:@"_"];
        if (![device isEqualToString:usbPrefix] && ![device hasPrefix:serialPrefix]) return NO;
        for (NSURLQueryItem *item in match.printerURI.queryItems) {
            if ([item.name isEqualToString:@"serial"] && item.value.length) {
                return [device isEqualToString:[serialPrefix stringByAppendingString:item.value]];
            }
        }
        return YES;
    }

    if (![device hasPrefix:wifiPrefix] || device.length == wifiPrefix.length) return NO;
    if (!match.printerURI) return YES;
    NSString *scanner = normalizedHost([device substringFromIndex:wifiPrefix.length]);
    NSString *printer = normalizedHost(match.resolvedPrinterHost ?: match.printerURI.host);
    if ([scanner isEqualToString:printer]) return YES;
    return [ipv4Addresses(printer) intersectsSet:ipv4Addresses(scanner) ?: [NSSet set]];
}

static NSString *txtValue(uint16_t recordLength, const unsigned char *record, const char *key) {
    uint8_t valueLength = 0;
    if (!recordLength || !record) return nil;
    const void *value = TXTRecordGetValuePtr(recordLength, record, key, &valueLength);
    return value ? [[NSString alloc] initWithBytes:value length:valueLength encoding:NSUTF8StringEncoding] : nil;
}

static void scannerResolved(DNSServiceRef ref, DNSServiceFlags flags, uint32_t interfaceIndex,
                            DNSServiceErrorType error, const char *name, const char *host, uint16_t port,
                            uint16_t recordLength, const unsigned char *record, void *context) {
    ScannerMatch *match = (__bridge ScannerMatch *)context;
    if (error != kDNSServiceErr_NoError || interfaceIndex != match.loopback || ntohs(port) != 18652) return;
    if (![txtValue(recordLength, record, "ty") isEqualToString:@"CANON Canon PIXMA MG6100"]) return;
    NSString *device = txtValue(recordLength, record, "mg6100series-device");
    if (!matchesDevice(match, device)) return;

    NSString *recordUUID = txtValue(recordLength, record, "uuid");
    // The bundled AirScan server also uses its UUID as its HTTP path.
    if (!recordUUID || ![recordUUID isEqualToString:txtValue(recordLength, record, "rs")]) return;
    match.uuid = [[NSUUID alloc] initWithUUIDString:recordUUID].UUIDString;
}

static void waitForResolution(DNSServiceRef ref, unsigned timeoutSeconds, BOOL (^resolved)(void)) {
    struct pollfd fd = {.fd = DNSServiceRefSockFD(ref), .events = POLLIN};
    uint64_t end = clock_gettime_nsec_np(CLOCK_MONOTONIC) + timeoutSeconds * NSEC_PER_SEC;
    while (!resolved()) {
        uint64_t now = clock_gettime_nsec_np(CLOCK_MONOTONIC);
        if (now >= end) break;
        int waitMs = (int)((end - now + NSEC_PER_MSEC - 1) / NSEC_PER_MSEC);
        int ready = poll(&fd, 1, waitMs);
        if (ready == 0) break;
        if (ready < 0 && errno == EINTR) continue;
        if (ready < 0 || !(fd.revents & POLLIN) || DNSServiceProcessResult(ref) != kDNSServiceErr_NoError) break;
    }
    DNSServiceRefDeallocate(ref);
}

static void printerResolved(DNSServiceRef ref, DNSServiceFlags flags, uint32_t interfaceIndex,
                            DNSServiceErrorType error, const char *name, const char *host, uint16_t port,
                            uint16_t recordLength, const unsigned char *record, void *context) {
    if (error != kDNSServiceErr_NoError || !host || !*host) return;
    ScannerMatch *match = (__bridge ScannerMatch *)context;
    match.resolvedPrinterHost = @(host);
}

static NSString *bonjourPrinterName(NSURLComponents *uri) {
    NSString *host = uri.host;
    NSString *suffix = @"._printer._tcp.local.";
    if (![host hasSuffix:@"."]) host = [host stringByAppendingString:@"."];
    if (![host.lowercaseString hasSuffix:suffix] || host.length <= suffix.length) return nil;
    return [host substringToIndex:host.length - suffix.length];
}

static NSString *discover(ScannerMatch *match, unsigned timeoutSeconds) {
    if ([match.printerURI.scheme.lowercaseString isEqualToString:@"dnssd"]) {
        NSString *name = bonjourPrinterName(match.printerURI);
        DNSServiceRef printerRef = NULL;
        if (!name || DNSServiceResolve(&printerRef, 0, kDNSServiceInterfaceIndexAny, name.UTF8String,
                                       "_printer._tcp", "local.", printerResolved, (__bridge void *)match) != kDNSServiceErr_NoError) return nil;
        waitForResolution(printerRef, 3, ^BOOL{ return match.resolvedPrinterHost != nil; });
        if (!match.resolvedPrinterHost) return nil;
    }

    match.loopback = if_nametoindex("lo0");
    if (!match.loopback) return nil;
    DNSServiceRef ref = NULL;
    const char *name = match.usb ? "Canon PIXMA MG6100 Series (USB)" : "Canon PIXMA MG6100 Series (Wi-Fi)";
    DNSServiceErrorType error = DNSServiceResolve(&ref, 0, match.loopback, name, "_uscan._tcp", "local.",
                                                  scannerResolved, (__bridge void *)match);
    if (error != kDNSServiceErr_NoError) return nil;
    waitForResolution(ref, timeoutSeconds, ^BOOL{ return match.uuid != nil; });
    return match.uuid;
}

static NSTask *localCommand(NSString *path, NSArray<NSString *> *arguments) {
    NSTask *task = [NSTask new];
    task.executableURL = [NSURL fileURLWithPath:path];
    task.arguments = arguments;
    NSMutableDictionary *environment = NSProcessInfo.processInfo.environment.mutableCopy;
    environment[@"CUPS_SERVER"] = @"/var/run/cupsd";
    environment[@"LC_ALL"] = @"C";
    task.environment = environment;
    return task;
}

static NSString *deviceURI(NSString *queue) {
    NSTask *task = localCommand(@"/usr/bin/lpstat", @[@"-v", queue]);
    NSPipe *stdoutPipe = [NSPipe pipe];
    task.standardOutput = stdoutPipe;
    task.standardError = NSFileHandle.fileHandleWithNullDevice;
    if (![task launchAndReturnError:nil]) return nil;
    NSData *data = stdoutPipe.fileHandleForReading.readDataToEndOfFile;
    [task waitUntilExit];
    if (task.terminationStatus != 0) return nil;

    NSString *output = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
    NSString *prefix = [NSString stringWithFormat:@"device for %@: ", queue];
    if (![output hasPrefix:prefix]) return nil;
    return [[output substringFromIndex:prefix.length] stringByTrimmingCharactersInSet:NSCharacterSet.newlineCharacterSet];
}

static BOOL validQueueTransport(ScannerMatch *match) {
    NSURLComponents *uri = match.printerURI;
    if (!uri.host.length) return NO;
    if (!match.usb) return [uri.scheme.lowercaseString isEqualToString:@"lpd"] ||
        ([uri.scheme.lowercaseString isEqualToString:@"dnssd"] && bonjourPrinterName(uri) != nil);
    if (![uri.scheme.lowercaseString isEqualToString:@"usb"] || ![uri.host.lowercaseString isEqualToString:@"canon"]) return NO;

    NSString *model = [uri.path.lowercaseString stringByReplacingOccurrencesOfString:@"+" withString:@" "];
    return model && [model rangeOfString:@"^/(?:canon |pixma |pixus )*mg61(?:00|10|20|30|40|50|70|80)(?: series)?$"
                                  options:NSRegularExpressionSearch].location != NSNotFound;
}

static NSArray<NSString *> *suppliesMetadata(NSData *templateData) {
    if (!templateData) return @[];
    NSString *ppd = [[NSString alloc] initWithData:templateData encoding:NSISOLatin1StringEncoding];
    NSString *filter = [NSString stringWithFormat:@"*cupsFilter: \"application/vnd.cups-command 0 %@\"", SuppliesFilter];
    NSArray<NSString *> *expected = @[filter, @"*cupsCommands: \"ReportLevels\"",
                                      @"*cupsMarkerNotice: \"Ink levels are estimated by the printer.\"",
                                      @"*cupsSNMPSupplies: False"];
    NSArray<NSString *> *lines = [[ppd stringByReplacingOccurrencesOfString:@"\t" withString:@" "]
                                componentsSeparatedByCharactersInSet:NSCharacterSet.newlineCharacterSet];
    for (NSString *line in expected) {
        if (![lines containsObject:line]) return @[];
    }
    return expected;
}

static NSData *updatedPPD(NSData *original, NSString *uuid, NSArray<NSString *> *supplies) {
    // Latin-1 round-trips the PPD byte-for-byte outside these metadata fields.
    NSString *ppd = [[NSString alloc] initWithData:original encoding:NSISOLatin1StringEncoding];
    if (![ppd hasPrefix:@"*PPD-Adobe:"] ||
        (![ppd containsString:RasterFilter] && ![ppd containsString:LegacyRasterFilter])) return nil;

    NSMutableArray<NSString *> *lines = [[ppd componentsSeparatedByString:@"\n"] mutableCopy];
    if ([lines.lastObject isEqualToString:@""]) [lines removeLastObject];
    NSMutableOrderedSet<NSString *> *commands = [NSMutableOrderedSet orderedSet];
    NSIndexSet *oldMetadata = [lines indexesOfObjectsPassingTest:^BOOL(NSString *line, NSUInteger index, BOOL *stop) {
        if (uuid && ([line hasPrefix:@"*APICADriver:"] || [line hasPrefix:@"*APScannerUUID:"] ||
                     [line hasPrefix:@"*APScannerModulePath:"])) return YES;
        if (!supplies.count) return NO;
        if ([line hasPrefix:@"*cupsCommands:"]) {
            NSArray<NSString *> *fields = [line componentsSeparatedByString:@"\""];
            if (fields.count >= 3) {
                for (NSString *command in [fields[1] componentsSeparatedByCharactersInSet:NSCharacterSet.whitespaceCharacterSet]) {
                    if (command.length) [commands addObject:command];
                }
            }
            return YES;
        }
        return ([line hasPrefix:@"*cupsFilter:"] &&
                ([line containsString:SuppliesFilter] || [line containsString:LegacySuppliesFilter])) ||
               [line hasPrefix:@"*cupsMarkerNotice:"] || [line hasPrefix:@"*cupsSNMPSupplies:"];
    }];
    [lines removeObjectsAtIndexes:oldMetadata];
    if (uuid) {
        [lines addObjectsFromArray:@[@"*APICADriver: True",
                                     [NSString stringWithFormat:@"*APScannerUUID: \"%@\"", uuid],
                                     [NSString stringWithFormat:@"*APScannerModulePath: \"%@\"", ScannerModule]]];
    }
    for (NSString *line in supplies) {
        if ([line hasPrefix:@"*cupsCommands:"]) {
            [commands addObject:@"ReportLevels"];
            [lines addObject:[NSString stringWithFormat:@"*cupsCommands: \"%@\"", [commands.array componentsJoinedByString:@" "]]];
        } else {
            [lines addObject:line];
        }
    }
    [lines addObject:@""];
    return [[lines componentsJoinedByString:@"\n"] dataUsingEncoding:NSISOLatin1StringEncoding];
}

static BOOL installPPD(NSString *queue, NSString *uri, NSData *current, NSData *updated) {
    if ([updated isEqualToData:current]) return YES;

    NSString *currentPath = [CUPSQueuePPDs stringByAppendingPathComponent:[queue stringByAppendingPathExtension:@"ppd"]];
    char work[] = "/private/tmp/mg6100series-pair.XXXXXX";
    if (!mkdtemp(work)) {
        report(@"could not create a private working directory");
        return NO;
    }
    NSString *directory = @(work);
    NSString *path = [directory stringByAppendingPathComponent:@"MG6100Series.ppd"];
    BOOL success = NO;
    if (![updated writeToFile:path atomically:YES]) {
        report(@"could not stage the updated PPD");
    } else if (![deviceURI(queue) isEqualToString:uri] || ![[NSData dataWithContentsOfFile:currentPath] isEqualToData:current]) {
        report(@"the queue changed while updating its PPD");
    } else {
        NSTask *task = localCommand(@"/usr/sbin/lpadmin", @[@"-p", queue, @"-P", path]);
        NSError *error = nil;
        if ([task launchAndReturnError:&error]) {
            [task waitUntilExit];
            success = task.terminationStatus == 0;
        } else {
            report(error.localizedDescription);
        }
    }
    [NSFileManager.defaultManager removeItemAtPath:directory error:nil];
    return success;
}

static BOOL applyLink(NSString *queue, NSString *uri, NSString *uuid, NSArray<NSString *> *supplies) {
    NSString *currentPath = [CUPSQueuePPDs stringByAppendingPathComponent:[queue stringByAppendingPathExtension:@"ppd"]];
    NSData *current = [NSData dataWithContentsOfFile:currentPath];
    NSData *updated = current ? updatedPPD(current, uuid, supplies) : nil;
    if (!updated) {
        report(@"the queue has no readable MG6100 Series OSS PPD");
        return NO;
    }
    return installPPD(queue, uri, current, updated);
}

static BOOL isNativePPD(NSString *ppd) {
    NSString *model = @"(?m)^\\*ModelName:[ \\t]*\"Canon PIXMA (?:MG6150|MG6100 Series OSS)\"[ \\t]*\\r?$";
    NSString *filter = @"(?m)^\\*cupsFilter:[ \\t]*\"application/vnd\\.cups-raster [0-9]+ /Library/Printers/CanonMG(?:6100Series|6150)/bin/rastertogutenprint\\.5\\.3\"[ \\t]*\\r?$";
    return [ppd hasPrefix:@"*PPD-Adobe:"] &&
           [ppd rangeOfString:model options:NSRegularExpressionSearch].location != NSNotFound &&
           [ppd rangeOfString:filter options:NSRegularExpressionSearch].location != NSNotFound;
}

static NSData *iconPPD(NSData *original) {
    if (!original) return nil;
    NSString *ppd = [[NSString alloc] initWithData:original encoding:NSISOLatin1StringEncoding];
    if (!isNativePPD(ppd)) return nil;

    NSString *icon = [NSString stringWithFormat:@"*APPrinterIconPath: \"%@\"", PrinterIcon];
    NSRegularExpression *oldIcon = [NSRegularExpression regularExpressionWithPattern:@"(?m)^\\*APPrinterIconPath:[^\\r\\n]*(?:\\r?\\n|$)" options:0 error:nil];
    NSRange all = NSMakeRange(0, ppd.length);
    NSArray<NSTextCheckingResult *> *matches = [oldIcon matchesInString:ppd options:0 range:all];
    if (matches.count == 1 && [[[ppd substringWithRange:matches.firstObject.range]
                              stringByTrimmingCharactersInSet:NSCharacterSet.newlineCharacterSet] isEqualToString:icon]) {
        return original;
    }
    NSMutableString *updated = [ppd mutableCopy];
    for (NSTextCheckingResult *match in matches.reverseObjectEnumerator) [updated deleteCharactersInRange:match.range];
    NSString *newline = [ppd containsString:@"\r\n"] ? @"\r\n" : @"\n";
    if (![updated hasSuffix:@"\n"]) [updated appendString:newline];
    [updated appendFormat:@"%@%@", icon, newline];
    return [updated dataUsingEncoding:NSISOLatin1StringEncoding];
}

static NSRange printSettingsRange(NSArray<NSString *> *lines, BOOL legacy) {
    NSUInteger first = [lines indexOfObject:legacy ? @"*ColorKeyWords: \"Quality\"" : @"*% Begin MG6100 print settings"];
    NSUInteger last = [lines indexOfObject:legacy ? @"*CloseUI: *Resolution" : @"*% End MG6100 print settings"];
    if (last == NSNotFound || first >= last) return NSMakeRange(NSNotFound, 0);
    return NSMakeRange(first, last - first + 1);
}

static NSDictionary<NSString *, NSString *> *brandedAttributes(NSArray<NSString *> *profile) {
    NSArray<NSString *> *keys = @[@"*ModelName:", @"*ShortNickName:", @"*NickName:", @"*Product:",
                                    @"*PCFileName:", @"*1284DeviceID:", @"*StpDriverName:",
                                    @"*StpDriverVersion:", @"*StpPPDLocation:", @"*StpDefaultDuplex:"];
    NSMutableDictionary<NSString *, NSString *> *attributes = [NSMutableDictionary dictionary];
    for (NSString *line in profile) {
        for (NSString *key in keys) {
            if ([line hasPrefix:key]) attributes[key] = line;
        }
    }
    return attributes.count == keys.count ? attributes : nil;
}

// Older queues could save conflicting choices. Use the new PPD's media rules to fix just those defaults.
static void resolveMediaDefaults(NSMutableArray<NSString *> *lines, NSArray<NSString *> *settings) {
    BOOL disc = [lines containsObject:@"*DefaultMediaType: DiscCompat"] || [lines containsObject:@"*DefaultMediaType: DiscOthers"];
    NSDictionary *fallbacks = @{@"*InputSlot": disc ? @"*DefaultInputSlot: CD" : @"*DefaultInputSlot: Rear",
                                @"*Duplex": @"*DefaultDuplex: None", @"*StpFullBleed": @"*DefaultStpFullBleed: False",
                                @"*Resolution": @"*DefaultResolution: 600dpi"};
    for (NSString *line in settings) {
        if (![line hasPrefix:@"*UIConstraints: *MediaType "]) continue;
        NSArray<NSString *> *parts = [line componentsSeparatedByString:@" "];
        if (parts.count != 5 || ![lines containsObject:[@"*DefaultMediaType: " stringByAppendingString:parts[2]]]) continue;
        NSString *fallback = fallbacks[parts[3]];
        if (!fallback) continue;
        NSString *saved = [NSString stringWithFormat:@"*Default%@: %@", [parts[3] substringFromIndex:1], parts[4]];
        NSUInteger index = [lines indexOfObject:saved];
        if (index != NSNotFound) lines[index] = fallback;
    }
}

static NSData *brandedPPD(NSData *original, NSDictionary<NSString *, NSString *> *attributes,
                          NSArray<NSString *> *settings) {
    NSString *ppd = [[NSString alloc] initWithData:original encoding:NSISOLatin1StringEncoding];
    ppd = [ppd stringByReplacingOccurrencesOfString:LegacyRasterFilter withString:RasterFilter];
    ppd = [ppd stringByReplacingOccurrencesOfString:LegacySuppliesFilter withString:SuppliesFilter];
    NSString *newline = [ppd containsString:@"\r\n"] ? @"\r\n" : @"\n";
    // Replace only the driver's quality controls. Keep queue defaults, scanner pairing and supply metadata.
    NSMutableArray<NSString *> *lines = [[ppd componentsSeparatedByString:newline] mutableCopy];
    NSRange previous = printSettingsRange(lines, NO);
    BOOL legacy = previous.location == NSNotFound;
    if (legacy) previous = printSettingsRange(lines, YES);
    if (previous.location == NSNotFound) return nil;

    // Upgrade the old plain-paper default once. The factory value follows
    // the installed profile, so later user changes to DefaultDuplex survive.
    if ([lines containsObject:@"*DefaultMediaType: Plain"] &&
        ![lines containsObject:attributes[@"*StpDefaultDuplex:"]]) {
        NSUInteger simplex = [lines indexOfObject:@"*DefaultDuplex: None"];
        if (simplex != NSNotFound) lines[simplex] = @"*DefaultDuplex: DuplexNoTumble";
    }

    BOOL high = [lines containsObject:@"*DefaultcupsPrintQuality: High"];
    if (legacy) {
        // Gutenprint encoded the high modes for plain, duplex, photo, disc and postcards as distinct resolutions.
        for (NSString *choice in @[@"600dpi", @"602x600dpi", @"604x600dpi", @"607x600dpi", @"609x600dpi", @"611x600dpi"]) {
            if ([lines containsObject:[@"*DefaultResolution: " stringByAppendingString:choice]]) high = YES;
        }
    }
    NSMutableArray<NSString *> *replacement = [settings mutableCopy];
    NSUInteger resolution = [replacement indexOfObject:@"*DefaultResolution: 600dpi"];
    NSUInteger quality = [replacement indexOfObject:@"*DefaultcupsPrintQuality: Normal"];
    if (resolution == NSNotFound || quality == NSNotFound) return nil;
    if (high) replacement[quality] = @"*DefaultcupsPrintQuality: High";
    else if ([lines containsObject:@"*DefaultResolution: 300dpi"]) replacement[resolution] = @"*DefaultResolution: 300dpi";
    // Previous colour defaults (Gray and Compatible) now use IJ Match.
    NSUInteger glossyInk = [replacement indexOfObject:@"*DefaultMGGlossyInk: IJ"];
    if (glossyInk != NSNotFound && [lines containsObject:@"*DefaultMGGlossyInk: Mono"])
        replacement[glossyInk] = @"*DefaultMGGlossyInk: Mono";
    [lines replaceObjectsInRange:previous withObjectsFromArray:replacement];
    resolveMediaDefaults(lines, settings);

    // Older installers appended these two presets separately.
    NSRange managed = NSMakeRange(previous.location, settings.count);
    NSIndexSet *oldPresets = [lines indexesOfObjectsPassingTest:^BOOL(NSString *line, NSUInteger index, BOOL *stop) {
        if (NSLocationInRange(index, managed)) return NO;
        return [line hasPrefix:@"*APPrinterPreset Color/Color:"] ||
               [line hasPrefix:@"*APPrinterPreset Grayscale/Grayscale:"];
    }];
    [lines removeObjectsAtIndexes:oldPresets];
    NSMutableString *result = [[lines componentsJoinedByString:newline] mutableCopy];
    for (NSString *key in [attributes.allKeys sortedArrayUsingSelector:@selector(compare:)]) {
        NSString *pattern = [NSString stringWithFormat:@"(?m)^%@[^\\r\\n]*",
                             [NSRegularExpression escapedPatternForString:key]];
        NSRange attributeRange = [result rangeOfString:pattern options:NSRegularExpressionSearch];
        if (attributeRange.location == NSNotFound) {
            if (![result hasSuffix:@"\n"]) [result appendString:newline];
            [result appendFormat:@"%@%@", attributes[key], newline];
        } else {
            [result replaceCharactersInRange:attributeRange withString:attributes[key]];
        }
    }
    return [result dataUsingEncoding:NSISOLatin1StringEncoding];
}

static int applyProfiles(BOOL branding) {
    struct stat iconStat;
    if (lstat(PrinterIcon.fileSystemRepresentation, &iconStat) != 0 || !S_ISREG(iconStat.st_mode) ||
        iconStat.st_uid != 0 || (iconStat.st_mode & (S_IWGRP | S_IWOTH))) {
        report(@"the bundled printer icon is missing or has unsafe permissions");
        return EXIT_FAILURE;
    }
    NSDictionary<NSString *, NSString *> *attributes = nil;
    NSArray<NSString *> *settings = nil;
    if (branding) {
        NSString *profile = [NSString stringWithContentsOfFile:DriverProfile encoding:NSISOLatin1StringEncoding error:nil];
        NSArray<NSString *> *lines = [profile componentsSeparatedByString:@"\n"];
        NSRange range = printSettingsRange(lines, NO);
        attributes = brandedAttributes(lines);
        if (!attributes || range.location == NSNotFound) {
            report(@"the installed driver profile is missing required metadata");
            return EXIT_FAILURE;
        }
        settings = [lines subarrayWithRange:range];
    }

    NSError *error = nil;
    NSArray<NSString *> *ppds = [NSFileManager.defaultManager contentsOfDirectoryAtPath:CUPSQueuePPDs error:&error];
    if (!ppds) {
        report(error.localizedDescription);
        return EXIT_FAILURE;
    }
    int status = EXIT_SUCCESS;
    for (NSString *file in [ppds sortedArrayUsingSelector:@selector(compare:)]) {
        if (![file.pathExtension isEqualToString:@"ppd"]) continue;
        NSData *current = [NSData dataWithContentsOfFile:[CUPSQueuePPDs stringByAppendingPathComponent:file]];
        NSData *updated = iconPPD(current);
        if (updated && attributes) {
            updated = brandedPPD(updated, attributes, settings);
            if (!updated) {
                report([NSString stringWithFormat:@"unrecognized print settings in %@", file]);
                status = EXIT_FAILURE;
                continue;
            }
        }
        if (!updated || [updated isEqualToData:current]) continue;

        NSString *queue = file.stringByDeletingPathExtension;
        NSString *uri = deviceURI(queue);
        if (uri && !installPPD(queue, uri, current, updated)) status = EXIT_FAILURE;
    }
    return status;
}

static NSString *queueOption(const cups_dest_t *destination, const char *key) {
    const char *value = cupsGetOption(key, destination->num_options, destination->options);
    return value ? @(value) : nil;
}

static NSString *queueTransport(NSString *uri) {
    if (!uri.length) return nil;
    NSURLComponents *device = [NSURLComponents componentsWithString:uri];
    NSString *scheme = device.scheme.lowercaseString;
    NSString *host = device.host.lowercaseString;
    if ([scheme isEqualToString:@"usb"] && [host isEqualToString:@"canon"]) return @"USB";
    if (([scheme isEqualToString:@"lpd"] && host.length) ||
        ([scheme isEqualToString:@"dnssd"] && bonjourPrinterName(device))) return @"WiFi";
    return nil;
}

static NSString *queueNameWithTransport(NSString *name, NSString *transport) {
    NSCharacterSet *whitespace = NSCharacterSet.whitespaceAndNewlineCharacterSet;
    NSString *base = [name stringByTrimmingCharactersInSet:whitespace];
    base = [base stringByReplacingOccurrencesOfString:@"(?:[ \\t]*\\((?:wi-?fi|usb)\\))+$"
                                          withString:@""
                                             options:NSRegularExpressionSearch | NSCaseInsensitiveSearch
                                               range:NSMakeRange(0, base.length)];
    return [NSString stringWithFormat:@"%@ (%@)", base.length ? base : @"Canon PIXMA MG6100 Series", transport];
}

static BOOL hasAirScanBinding(NSString *ppd, NSString *uuid) {
    NSString *module = [NSString stringWithFormat:@"*APScannerModulePath: \"%@\"", ScannerModule];
    NSString *identity = [NSString stringWithFormat:@"*APScannerUUID: \"%@\"", uuid];
    return [ppd containsString:module] && [ppd containsString:@"*APICADriver: True"] &&
           [ppd rangeOfString:identity options:NSCaseInsensitiveSearch].location != NSNotFound;
}

static int pairQueue(NSString *queue, NSString *uri, BOOL usb, NSString *currentProfile) {
    BOOL automatic = currentProfile != nil;
    ScannerMatch *match = [ScannerMatch new];
    match.usb = usb;
    match.printerURI = [NSURLComponents componentsWithString:uri];
    if (!validQueueTransport(match)) {
        if (automatic) return 2;
        report(@"the named queue does not use the requested Canon transport");
        return EXIT_FAILURE;
    }

    NSString *uuid = discover(match, automatic ? 3 : 10);
    if (automatic) {
        if (!uuid) return 2;
        if (hasAirScanBinding(currentProfile, uuid)) return EXIT_SUCCESS;
    }
    NSArray<NSString *> *supplies = suppliesMetadata([NSData dataWithContentsOfFile:DriverProfile]);
    if (!uuid && !supplies.count) return 2;
    return applyLink(queue, uri, uuid, supplies) ? EXIT_SUCCESS : EXIT_FAILURE;
}

static BOOL setQueueName(NSString *queue, NSString *name) {
    NSTask *task = localCommand(@"/usr/sbin/lpadmin", @[@"-p", queue, @"-D", name]);
    NSError *error = nil;
    if ([task launchAndReturnError:&error]) {
        [task waitUntilExit];
        if (task.terminationStatus == 0) return YES;
    }
    report([NSString stringWithFormat:@"could not update the display name for %@%@", queue,
            error ? [@": " stringByAppendingString:error.localizedDescription] : @""]);
    return NO;
}

static int applyQueues(BOOL syncScanners) {
    cupsSetServer("/var/run/cupsd");
    cups_dest_t *destinations = NULL;
    int count = cupsGetDests(&destinations);
    int status = EXIT_SUCCESS;
    for (int index = 0; index < count; index++) {
        const cups_dest_t *destination = &destinations[index];
        if (destination->instance) continue;
        NSString *uri = queueOption(destination, "device-uri");
        NSString *transport = queueTransport(uri);
        if (!transport) continue;

        NSString *queue = @(destination->name);
        NSString *path = [CUPSQueuePPDs stringByAppendingPathComponent:[queue stringByAppendingPathExtension:@"ppd"]];
        NSString *ppd = [NSString stringWithContentsOfFile:path encoding:NSISOLatin1StringEncoding error:nil];
        if (!isNativePPD(ppd)) continue;

        NSString *current = queueOption(destination, "printer-info");
        NSString *name = queueNameWithTransport(current, transport);
        if (![name isEqualToString:current] && [deviceURI(queue) isEqualToString:uri] && !setQueueName(queue, name)) {
            status = EXIT_FAILURE;
        }
        NSString *state = queueOption(destination, "printer-state");
        if (syncScanners && ![state isEqualToString:@"4"]) {
            int result = pairQueue(queue, uri, [transport isEqualToString:@"USB"], ppd);
            if (result == EXIT_FAILURE) status = EXIT_FAILURE;
        }
    }
    cupsFreeDests(count, destinations);
    return status;
}

int main(int argc, char **argv) {
    @autoreleasepool {
        const char *usage = "Usage: mg6100series-pair-scanner WiFi|USB [QUEUE]\n"
                            "       mg6100series-pair-scanner --discover WiFi|USB\n"
                            "       mg6100series-pair-scanner --apply-icons | --apply-branding | --apply-names | --sync-queues\n";
        if (argc == 2 && (strcmp(argv[1], "-h") == 0 || strcmp(argv[1], "--help") == 0)) {
            puts(usage);
            return EXIT_SUCCESS;
        }
        if (argc == 2 && strcmp(argv[1], "--apply-icons") == 0) return applyProfiles(NO);
        if (argc == 2 && strcmp(argv[1], "--apply-branding") == 0) return applyProfiles(YES);
        if (argc == 2 && strcmp(argv[1], "--apply-names") == 0) return applyQueues(NO);
        if (argc == 2 && strcmp(argv[1], "--sync-queues") == 0) return applyQueues(YES);
        BOOL discoveryOnly = argc == 3 && strcmp(argv[1], "--discover") == 0;
        NSString *transport = argc == 2 || argc == 3 ? @(argv[discoveryOnly ? 2 : 1]) : @"";
        BOOL usb = [transport isEqualToString:@"USB"];
        if (!usb && ![transport isEqualToString:@"WiFi"]) {
            fprintf(stderr, "%s\n", usage);
            return EXIT_FAILURE;
        }

        if (discoveryOnly) {
            ScannerMatch *match = [ScannerMatch new];
            match.usb = usb;
            NSString *uuid = discover(match, 3);
            if (!uuid) return 2;
            puts(uuid.UTF8String);
            return EXIT_SUCCESS;
        }

        NSString *queue = argc == 3 ? @(argv[2]) : [@"Canon_MG6100_Series_OSS_" stringByAppendingString:transport];
        NSString *uri = deviceURI(queue);
        return uri ? pairQueue(queue, uri, usb, nil) : 2;
    }
}
