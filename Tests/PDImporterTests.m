#import <XCTest/XCTest.h>
#import <dispatch/dispatch.h>
#import "PDImporter.h"

@interface PDImporterTests : XCTestCase
@end

@implementation PDImporterTests

- (NSDictionary *)ticket:(NSString *)identifier status:(NSString *)status {
    return @{
        @"id": identifier,
        @"title": @"Заменить фонарь",
        @"district": @"Северный",
        @"status": status,
        @"details": @"Над входом в библиотеку",
        @"updatedAt": @"2024-02-29T23:59:59Z",
        @"category": @"Освещение"
    };
}

- (NSData *)json:(id)object {
    NSData *data = [NSJSONSerialization dataWithJSONObject:object options:0 error:NULL];
    XCTAssertNotNil(data);
    return data;
}

- (void)testValidBatchPreservesOrderAndDropsUnknownFields {
    PDImporter *importer = [[PDImporter alloc] init];
    NSArray *expected = @[[self ticket:@"3" status:@"progress"],
                          [self ticket:@"2" status:@"done"],
                          [self ticket:@"1" status:@"open"]];
    NSMutableDictionary *first = [expected.firstObject mutableCopy];
    first[@"extra"] = @42;
    NSMutableData *source = [[self json:@[first, expected[1], expected[2]]] mutableCopy];
    XCTestExpectation *done = [self expectationWithDescription:@"Validated records"];
    [importer parseData:source completion:^(NSArray *records, NSError *error) {
        XCTAssertTrue(NSThread.isMainThread);
        XCTAssertNil(error);
        XCTAssertEqualObjects(records, expected);
        [done fulfill];
    }];
    // Mutating the caller's buffer after submission cannot affect the import.
    [source setLength:0];
    [self waitForExpectationsWithTimeout:5 handler:nil];
}

- (void)testEmptyArrayIsAValidSnapshot {
    PDImporter *importer = [[PDImporter alloc] init];
    XCTestExpectation *done = [self expectationWithDescription:@"Empty snapshot"];
    [importer parseData:[self json:@[]] completion:^(NSArray *records, NSError *error) {
        XCTAssertNil(error);
        XCTAssertEqualObjects(records, @[]);
        [done fulfill];
    }];
    [self waitForExpectationsWithTimeout:5 handler:nil];
}

- (void)testBadRowsRejectTheEntireBatch {
    PDImporter *importer = [[PDImporter alloc] init];
    NSDictionary *valid = [self ticket:@"1" status:@"open"];
    NSMutableDictionary *missing = [[self ticket:@"2" status:@"progress"] mutableCopy];
    [missing removeObjectForKey:@"category"];
    NSMutableArray<NSData *> *invalid = [NSMutableArray arrayWithArray:@[
        [@"[{" dataUsingEncoding:NSUTF8StringEncoding],
        [self json:valid],
        [self json:@[valid, NSNull.null]],
        [self json:@[valid, missing]],
        [self json:@[valid, [self ticket:@"1" status:@"done"]]]
    ]];
    for (NSDictionary *patch in @[
        @{@"title": @" \n "}, @{@"district": @1}, @{@"details": NSNull.null},
        @{@"id": @" 2"}, @{@"status": @"closed"},
        @{@"updatedAt": @"2023-02-29T12:00:00Z"},
        @{@"updatedAt": @"2024-02-29T12:00:00+00:00"},
        @{@"updatedAt": @"2024-02-29T24:00:00Z"}
    ]) {
        NSMutableDictionary *bad = [[self ticket:@"2" status:@"open"] mutableCopy];
        [bad addEntriesFromDictionary:patch];
        [invalid addObject:[self json:@[valid, bad]]];
    }

    XCTestExpectation *done = [self expectationWithDescription:@"No partial imports"];
    done.expectedFulfillmentCount = invalid.count;
    [invalid enumerateObjectsUsingBlock:^(NSData *data, NSUInteger index, BOOL *stop) {
        [importer parseData:data completion:^(NSArray *records, NSError *error) {
            XCTAssertTrue(NSThread.isMainThread);
            XCTAssertNil(records, @"Invalid batch %lu", (unsigned long)index);
            XCTAssertEqualObjects(error.domain, @"PermitDesk.Import");
            [done fulfill];
        }];
    }];
    [self waitForExpectationsWithTimeout:5 handler:nil];
}

- (void)testCancellationAlsoSuppressesAnAlreadyQueuedCallback {
    PDImporter *importer = [[PDImporter alloc] init];
    XCTestExpectation *drained = [self expectationWithDescription:@"Main queue drained"];
    dispatch_async(dispatch_get_main_queue(), ^{
        NSOperation *operation = [importer parseData:[self json:@[]]
                                         completion:^(NSArray *records, NSError *error) {
            XCTFail(@"Cancelled import delivered a result");
        }];
        // The worker has enqueued delivery, but this main-queue block still owns the turn.
        [operation waitUntilFinished];
        [operation cancel];
        dispatch_async(dispatch_get_main_queue(), ^{ [drained fulfill]; });
    });
    [self waitForExpectationsWithTimeout:5 handler:nil];
}

@end
