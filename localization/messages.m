#import "messages.h"

static NSDictionary *catalog(NSURL *directory, NSString *language) {
    NSURL *file = [directory URLByAppendingPathComponent:[language stringByAppendingPathExtension:@"strings"]];
    return [NSDictionary dictionaryWithContentsOfURL:file];
}

NSString *MGMessage(NSString *key) {
    static NSDictionary *messages;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSURL *bin = NSBundle.mainBundle.executableURL.URLByDeletingLastPathComponent;
        NSURL *directory = [bin.URLByDeletingLastPathComponent URLByAppendingPathComponent:@"share/localization"];
        NSDictionary *environment = NSProcessInfo.processInfo.environment;
        NSString *locale = nil;
        for (NSString *name in @[@"LC_ALL", @"LC_MESSAGES", @"LANG"]) {
            locale = environment[name];
            if (locale.length) break;
        }
        if (!locale.length) locale = NSLocale.preferredLanguages.firstObject;
        NSString *language = [[locale componentsSeparatedByCharactersInSet:
                               [NSCharacterSet characterSetWithCharactersInString:@"-_.@"]] firstObject].lowercaseString;
        NSMutableDictionary *table = [catalog(directory, @"en") mutableCopy];
        if (language.length == 2 && [language rangeOfCharacterFromSet:
            [NSCharacterSet lowercaseLetterCharacterSet].invertedSet].location == NSNotFound &&
            ![language isEqualToString:@"en"]) {
            [table addEntriesFromDictionary:catalog(directory, language) ?: @{}];
        }
        messages = table;
    });
    return messages[key] ?: key;
}

// The CUPS ink filter also needs a preformatted message safe to write from SIGALRM.
void mg_copy_message(char *buffer, size_t size, const char *key) {
    @autoreleasepool {
        strlcpy(buffer, MGMessage(@(key)).UTF8String, size);
    }
}
