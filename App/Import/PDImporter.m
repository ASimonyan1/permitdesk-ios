#import "PDImporter.h"
#import <dispatch/dispatch.h>

typedef NSDictionary<NSString *, NSString *> PDRecord;

typedef NS_ENUM(NSInteger, PDImportError) {
    PDInvalidDocument = 1,
    PDInvalidField,
    PDDuplicateIdentifier,
};

static NSError *ImportError(PDImportError code, NSString *message) {
    return [NSError errorWithDomain:@"PermitDesk.Import" code:code
                          userInfo:@{NSLocalizedDescriptionKey: message}];
}

@interface PDImportOperation : NSOperation
@property (atomic, copy, nullable) NSData *payload;
@property (atomic, copy, nullable) PDImportCompletion delivery;
- (NSArray<PDRecord *> *)validateData:(NSData *)data error:(NSError *__strong *)error;
@end

@implementation PDImportOperation

- (void)cancel {
    // NSOperation can already be finished while the main queue is busy.
    self.delivery = nil;
    [super cancel];
    self.payload = nil;
}

- (void)main {
    @autoreleasepool {
        NSData *data = self.payload;
        self.payload = nil;
        if (!data || self.isCancelled) return;

        NSError *error = nil;
        NSArray<PDRecord *> *records = [self validateData:data error:&error];
        if (self.isCancelled) return;
        dispatch_async(dispatch_get_main_queue(), ^{
            PDImportCompletion completion = self.delivery;
            self.delivery = nil;
            if (completion && !self.isCancelled) completion(records, error);
        });
    }
}

- (NSArray<PDRecord *> *)validateData:(NSData *)data error:(NSError *__strong *)error {
    id json = [NSJSONSerialization JSONObjectWithData:data options:0 error:NULL];
    if (![json isKindOfClass:NSArray.class]) {
        *error = ImportError(PDInvalidDocument, @"Ожидается массив заявок в формате JSON.");
        return nil;
    }

    NSArray *rows = json;
    NSArray *fields = @[@"id", @"title", @"district", @"status", @"details", @"updatedAt", @"category"];
    NSSet *statuses = [NSSet setWithArray:@[@"open", @"progress", @"done"]];
    NSCharacterSet *spaces = NSCharacterSet.whitespaceAndNewlineCharacterSet;
    NSISO8601DateFormatter *utc = [[NSISO8601DateFormatter alloc] init];
    utc.timeZone = [NSTimeZone timeZoneForSecondsFromGMT:0];
    utc.formatOptions = NSISO8601DateFormatWithInternetDateTime;
    NSMutableSet *seen = [NSMutableSet set];
    NSMutableArray<PDRecord *> *result = [NSMutableArray arrayWithCapacity:rows.count];

    for (NSUInteger i = 0; i < rows.count; ++i) {
        if (self.isCancelled) return nil;
        @autoreleasepool {
            id row = rows[i];
            if (![row isKindOfClass:NSDictionary.class]) {
                *error = ImportError(PDInvalidDocument, [NSString stringWithFormat:
                    @"Заявка №%lu должна быть объектом JSON.", (unsigned long)i + 1]);
                return nil;
            }
            NSMutableDictionary<NSString *, NSString *> *record = [NSMutableDictionary dictionary];
            for (NSString *key in fields) {
                NSString *value = row[key];
                if (![value isKindOfClass:NSString.class] ||
                    [value stringByTrimmingCharactersInSet:spaces].length == 0) {
                    *error = ImportError(PDInvalidField, [NSString stringWithFormat:
                        @"Проверьте поле «%@» в заявке №%lu.", key, (unsigned long)i + 1]);
                    return nil;
                }
                record[key] = value;
            }

            NSString *identifier = record[@"id"];
            if (![identifier isEqualToString:[identifier stringByTrimmingCharactersInSet:spaces]]) {
                *error = ImportError(PDInvalidField, @"Уберите пробелы по краям идентификатора.");
                return nil;
            }
            if ([seen containsObject:identifier]) {
                *error = ImportError(PDDuplicateIdentifier, [NSString stringWithFormat:
                    @"Идентификатор заявки №%lu повторяется.", (unsigned long)i + 1]);
                return nil;
            }
            if (![statuses containsObject:record[@"status"]]) {
                *error = ImportError(PDInvalidField, [NSString stringWithFormat:
                    @"Неизвестный статус заявки №%lu.", (unsigned long)i + 1]);
                return nil;
            }
            // Round-trip rejects normalized dates, offsets and trailing junk.
            NSString *timestamp = record[@"updatedAt"];
            NSDate *date = timestamp.length == 20 ? [utc dateFromString:timestamp] : nil;
            if (!date || ![[utc stringFromDate:date] isEqualToString:timestamp]) {
                *error = ImportError(PDInvalidField, [NSString stringWithFormat:
                    @"Проверьте дату обновления заявки №%lu. Нужна дата UTC с точностью до секунды.",
                    (unsigned long)i + 1]);
                return nil;
            }
            [seen addObject:identifier];
            [result addObject:[record copy]];
        }
    }
    return [result copy];
}

@end

@implementation PDImporter {
    NSOperationQueue *_queue;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _queue = [[NSOperationQueue alloc] init];
        _queue.name = @"PermitDesk.Import";
        _queue.qualityOfService = NSQualityOfServiceUserInitiated;
        _queue.maxConcurrentOperationCount = 1;
    }
    return self;
}

- (NSOperation *)parseData:(NSData *)data completion:(PDImportCompletion)completion {
    PDImportOperation *operation = [[PDImportOperation alloc] init];
    operation.payload = data;
    operation.delivery = completion;
    [_queue addOperation:operation];
    return operation;
}

@end
