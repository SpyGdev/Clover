#import "companion/Draft.h"

int main(int argc, char **argv) {
    @autoreleasepool {
        if (argc != 3) return 2;
        NSString *problem = nil;
        NSData *data = CloverDraftPackage([NSData dataWithContentsOfFile:@(argv[1])], &problem);
        if (!data) { NSLog(@"%@", problem); return 1; }
        NSError *error = nil;
        if (![data writeToFile:@(argv[2]) options:NSDataWritingWithoutOverwriting error:&error]) {
            NSLog(@"%@", error); return 1;
        }
    }
    return 0;
}
