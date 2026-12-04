#import "IdensicMobileSdkPluginChannel.h"

@implementation IdensicMobileSdkPluginChannel

+ (void)invokeMethod:(NSString *)method
           arguments:(id)arguments
           onChannel:(FlutterMethodChannel *)channel
              result:(FlutterResult)callback {
    @try {
        [channel invokeMethod:method arguments:arguments result:callback];
    } @catch (NSException *exception) {
        NSLog(@"IdensicMobileSdkPlugin: %@ is not delivered, the Flutter engine is not running: %@", method, exception.reason);
        if (callback) {
            callback(nil);
        }
    }
}

+ (void)reply:(FlutterResult)result withValue:(id)value {
    @try {
        result(value);
    } @catch (NSException *exception) {
        NSLog(@"IdensicMobileSdkPlugin: the result is not delivered, the Flutter engine is not running: %@", exception.reason);
    }
}

@end
