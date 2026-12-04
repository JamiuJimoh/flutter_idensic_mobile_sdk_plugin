#import <Flutter/Flutter.h>

NS_ASSUME_NONNULL_BEGIN

/// Talks to Dart on behalf of the SDK callbacks. Flutter raises an NSException when a message
/// goes to an engine whose shell is already torn down (e.g. its FlutterViewController was
/// deallocated while the SDK screen was still alive), so the calls are made and caught here:
/// Swift can't catch NSExceptions, and they must not unwind through Swift frames.
@interface IdensicMobileSdkPluginChannel : NSObject

/// When the engine is gone, `callback` gets nil instead of the Dart reply.
+ (void)invokeMethod:(NSString *)method
           arguments:(nullable id)arguments
           onChannel:(FlutterMethodChannel *)channel
              result:(nullable FlutterResult)callback NS_SWIFT_NAME(invokeMethod(_:arguments:on:result:));

+ (void)reply:(FlutterResult)result withValue:(nullable id)value NS_SWIFT_NAME(reply(_:with:));

@end

NS_ASSUME_NONNULL_END
