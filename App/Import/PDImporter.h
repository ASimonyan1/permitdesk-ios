#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

typedef void (^PDImportCompletion)(
    NSArray<NSDictionary<NSString *, NSString *> *> * _Nullable records,
    NSError * _Nullable error
);

/// Validates a complete JSON array off the main thread. A bad row rejects the
/// entire batch. Completion runs asynchronously on the main queue.
@interface PDImporter : NSObject

/// Keep the returned operation to cancel pending work or a queued delivery.
/// Cancelling before delivery suppresses both success and failure callbacks.
- (NSOperation *)parseData:(NSData *)data
                completion:(PDImportCompletion)completion NS_SWIFT_NAME(parse(data:completion:));

@end

NS_ASSUME_NONNULL_END
