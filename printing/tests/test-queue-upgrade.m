// Exercise the installer transformation in memory, without reading or updating any CUPS queues.
#define main scanner_main
#import "../../mg6100series-pair-scanner.m"
#undef main
#include <assert.h>

int main(int argc, char **argv) {
    @autoreleasepool {
        assert(argc == 2);
        NSString *profile = [NSString stringWithContentsOfFile:@(argv[1]) encoding:NSISOLatin1StringEncoding error:nil];
        assert(isNativePPD(profile));
        NSArray *lines = [profile componentsSeparatedByString:@"\n"];
        NSDictionary *attributes = brandedAttributes(lines);
        NSRange range = printSettingsRange(lines, NO);
        assert(attributes && range.location != NSNotFound);
        NSArray *settings = [lines subarrayWithRange:range];
        NSString *block = [settings componentsJoinedByString:@"\n"];
        assert([lines containsObject:@"*DefaultDuplex: DuplexNoTumble"]);
        assert([lines containsObject:@"*StpDefaultDuplex: DuplexNoTumble"]);
        for (NSString *preset in @[@"DocumentColorDuplex", @"DocumentColorSimplex",
                                   @"DocumentGrayDuplex", @"DocumentGraySimplex"]) {
            NSString *key = [NSString stringWithFormat:@"*APPrinterPreset %@/", preset];
            assert([block containsString:key]);
        }
        assert(![block containsString:@"*APPrinterPreset GlossyPhoto/"]);
        assert(![block containsString:@"*APPrinterPreset GlossyPlusII/"]);
        assert(![block containsString:@"*APPrinterPreset PhotoCompatible/"]);
        assert(![block containsString:@"*MGGlossyInk Compatible"]);
        assert(![block containsString:@"*APPrinterPreset GlossyGray/"]);
        assert(![block containsString:@"*APPrinterPreset GlossyPlusIIGray/"]);
        assert(![block containsString:@"*APPrinterPreset GlossyVivid/"]);
        assert(![block containsString:@"*MGGlossyInk Gray"]);
        // The print panel filters by graphics type before showing presets.
        for (NSString *preset in @[@"GlossyIJ", @"Glossy2IJ", @"DocumentGlossyIJ", @"DocumentGlossy2IJ"]) {
            NSString *key = [NSString stringWithFormat:@"*APPrinterPreset %@/", preset];
            NSArray *parts = [block componentsSeparatedByString:key];
            assert(parts.count == 2);
            NSString *choices = [[parts.lastObject componentsSeparatedByString:@"\n*End"] firstObject];
            NSString *type = [preset hasPrefix:@"Document"] ? @"General" : @"Photo";
            assert([choices containsString:[@"com.apple.print.preset.graphicsType " stringByAppendingString:type]]);
            assert([choices containsString:@"*StpImageType Photo"]);
            assert(![choices containsString:@"*PageSize "]);
        }
        assert([block containsString:@"*APPrinterPreset PhotoBlackWhite/"]);
        assert([block containsString:@"*DefaultMGGlossyInk: IJ"]);
        assert([block containsString:@"*APPrinterPreset CDHigh/"]);

        NSString *queue = [profile stringByReplacingOccurrencesOfString:@"*DefaultColorModel: RGB"
                                                             withString:@"*DefaultColorModel: Gray"];
        queue = [queue stringByAppendingString:@"*APScannerUUID: \"fixture\"\n*cupsCommands: \"ReportLevels\"\n"];
        NSString *legacy = @"*ColorKeyWords: \"Quality\"\n*DefaultStpQuality: Standard\n"
                            "*DefaultResolution: 601x600dpi\n*CloseUI: *Resolution";
        // Both older managed queues and legacy queues shipped with duplex off.
        NSString *prior = [queue stringByReplacingOccurrencesOfString:@"DefaultDuplex: DuplexNoTumble"
                                                           withString:@"DefaultDuplex: None"];
        NSData *updatedQueue = brandedPPD([prior dataUsingEncoding:NSISOLatin1StringEncoding], attributes, settings);
        assert([updatedQueue isEqualToData:[queue dataUsingEncoding:NSISOLatin1StringEncoding]]);
        NSString *old = [prior stringByReplacingOccurrencesOfString:block withString:legacy];
        old = [old stringByAppendingString:@"*APPrinterPreset Color/Color: \"*ColorModel RGB\"\n"
                                            "*APPrinterPreset Grayscale/Grayscale: \"*ColorModel Gray\"\n"];
        for (NSString *newline in @[@"\n", @"\r\n"]) {
            NSString *input = [old stringByReplacingOccurrencesOfString:@"\n" withString:newline];
            NSString *expected = [queue stringByReplacingOccurrencesOfString:@"\n" withString:newline];
            NSData *updated = brandedPPD([input dataUsingEncoding:NSISOLatin1StringEncoding], attributes, settings);
            assert([updated isEqualToData:[expected dataUsingEncoding:NSISOLatin1StringEncoding]]);
            assert([updated isEqualToData:brandedPPD(updated, attributes, settings)]);
        }

        // Preserve a selected short edge and any subsequent change back to simplex.
        NSString *shortEdge = [prior stringByReplacingOccurrencesOfString:@"*DefaultDuplex: None"
                                                               withString:@"*DefaultDuplex: DuplexTumble"];
        NSData *flipped = brandedPPD([shortEdge dataUsingEncoding:NSISOLatin1StringEncoding], attributes, settings);
        NSString *expectedFlip = [queue stringByReplacingOccurrencesOfString:@"*DefaultDuplex: DuplexNoTumble"
                                                                  withString:@"*DefaultDuplex: DuplexTumble"];
        assert([flipped isEqualToData:[expectedFlip dataUsingEncoding:NSISOLatin1StringEncoding]]);
        NSString *single = [queue stringByReplacingOccurrencesOfString:@"*DefaultDuplex: DuplexNoTumble"
                                                            withString:@"*DefaultDuplex: None"];
        NSData *simplex = [single dataUsingEncoding:NSISOLatin1StringEncoding];
        assert([brandedPPD(simplex, attributes, settings) isEqualToData:simplex]);

        NSString *draft = [old stringByReplacingOccurrencesOfString:@"*DefaultResolution: 601x600dpi"
                                                          withString:@"*DefaultResolution: 300dpi"];
        NSData *plain = brandedPPD([draft dataUsingEncoding:NSISOLatin1StringEncoding], attributes, settings);
        assert([[[NSString alloc] initWithData:plain encoding:NSISOLatin1StringEncoding]
                containsString:@"*DefaultResolution: 300dpi"]);
        NSString *glossy = [draft stringByReplacingOccurrencesOfString:@"*DefaultMediaType: Plain"
                                                            withString:@"*DefaultMediaType: GlossyPaper"];
        glossy = [glossy stringByReplacingOccurrencesOfString:@"*DefaultInputSlot: AutoSwitch" withString:@"*DefaultInputSlot: Cassette"];
        glossy = [glossy stringByReplacingOccurrencesOfString:@"*DefaultDuplex: None" withString:@"*DefaultDuplex: DuplexTumble"];
        NSData *photo = brandedPPD([glossy dataUsingEncoding:NSISOLatin1StringEncoding], attributes, settings);
        NSString *fixed = [[NSString alloc] initWithData:photo encoding:NSISOLatin1StringEncoding];
        assert([fixed containsString:@"*DefaultMediaType: GlossyPaper"] && [fixed containsString:@"*DefaultInputSlot: Rear"] &&
               [fixed containsString:@"*DefaultResolution: 600dpi"] && [fixed containsString:@"*DefaultDuplex: None"]);

        NSString *disc = [glossy stringByReplacingOccurrencesOfString:@"*DefaultMediaType: GlossyPaper"
                                                           withString:@"*DefaultMediaType: DiscCompat"];
        disc = [disc stringByReplacingOccurrencesOfString:@"*DefaultPageSize: Letter" withString:@"*DefaultPageSize: CD5Inch"];
        disc = [disc stringByReplacingOccurrencesOfString:@"*DefaultStpFullBleed: False" withString:@"*DefaultStpFullBleed: True"];
        NSData *label = brandedPPD([disc dataUsingEncoding:NSISOLatin1StringEncoding], attributes, settings);
        fixed = [[NSString alloc] initWithData:label encoding:NSISOLatin1StringEncoding];
        assert([fixed containsString:@"*DefaultInputSlot: CD"] && [fixed containsString:@"*DefaultStpFullBleed: False"] &&
               [fixed containsString:@"*DefaultResolution: 600dpi"] && [fixed containsString:@"*DefaultDuplex: None"]);

        // Translate the old photo mode and preserve the quality default on later upgrades.
        NSString *high = [queue stringByReplacingOccurrencesOfString:@"*DefaultcupsPrintQuality: Normal"
                                                           withString:@"*DefaultcupsPrintQuality: High"];
        NSString *photoHigh = [old stringByReplacingOccurrencesOfString:@"*DefaultResolution: 601x600dpi"
                                                             withString:@"*DefaultResolution: 604x600dpi"];
        NSData *migrated = brandedPPD([photoHigh dataUsingEncoding:NSISOLatin1StringEncoding], attributes, settings);
        assert([migrated isEqualToData:[high dataUsingEncoding:NSISOLatin1StringEncoding]]);
        NSString *stale = [high stringByReplacingOccurrencesOfString:@"*APPrinterPreset PhotoBlackWhite/"
                                                           withString:@"*APPrinterPreset PhotoCompatible/"];
        stale = [stale stringByReplacingOccurrencesOfString:@"*DefaultMGGlossyInk: IJ"
                                                withString:@"*DefaultMGGlossyInk: Compatible"];
        NSData *updated = brandedPPD([stale dataUsingEncoding:NSISOLatin1StringEncoding], attributes, settings);
        assert([updated isEqualToData:[high dataUsingEncoding:NSISOLatin1StringEncoding]]);
        NSString *optedIn = [high stringByReplacingOccurrencesOfString:@"*DefaultMGGlossyInk: IJ"
                                                            withString:@"*DefaultMGGlossyInk: Mono"];
        NSData *custom = [optedIn dataUsingEncoding:NSISOLatin1StringEncoding];
        assert([custom isEqualToData:brandedPPD(custom, attributes, settings)]);
        NSString *previous = [high stringByReplacingOccurrencesOfString:@"*DefaultMGGlossyInk: IJ"
                                                             withString:@"*DefaultMGGlossyInk: Gray"];
        previous = [previous stringByReplacingOccurrencesOfString:@"*APPrinterPreset GlossyIJ/"
                                                       withString:@"*APPrinterPreset GlossyGray/"];
        updated = brandedPPD([previous dataUsingEncoding:NSISOLatin1StringEncoding], attributes, settings);
        assert([updated isEqualToData:[high dataUsingEncoding:NSISOLatin1StringEncoding]]);
        assert([updated isEqualToData:brandedPPD(updated, attributes, settings)]);
    }
}
