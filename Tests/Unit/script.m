/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */

#import <Foundation/Foundation.h>
#import "Testing.h"
#import "IMResources.h"

/* Runs the script and the run loop until it is done. */
static NSString *run(IMScript *script, NSTimeInterval cancelAfter, NSMutableArray *lines)
{
  __block BOOL over = NO;
  __block NSString *result = nil;
  NSDate *limit = [NSDate dateWithTimeIntervalSinceNow: 20];
  NSDate *stop = [NSDate dateWithTimeIntervalSinceNow: cancelAfter];
  BOOL cancelled = NO;

  [script start: ^(NSString *line) { [lines addObject: line]; }
           done: ^(NSString *error) { result = [error copy]; over = YES; }];
  while (!over && [limit timeIntervalSinceNow] > 0)
    {
      [[NSRunLoop currentRunLoop] runMode: NSDefaultRunLoopMode
        beforeDate: [NSDate dateWithTimeIntervalSinceNow: 0.1]];
      if (!cancelled && cancelAfter > 0 && [stop timeIntervalSinceNow] < 0)
        {
          [script cancel];
          cancelled = YES;
        }
    }
  return over ? result : @"timeout";
}

int main(void)
{
  @autoreleasepool
    {
      NSString *support = [NSTemporaryDirectory() stringByAppendingPathComponent:
        [[NSProcessInfo processInfo] globallyUniqueString]];
      IMResources *r = [[IMResources alloc] initWithBundled: support support: support];
      NSMutableArray *lines = [NSMutableArray array];

      [[NSFileManager defaultManager] createDirectoryAtPath: [r folder]
        withIntermediateDirectories: YES attributes: nil error: NULL];
      [@"echo one\necho two\n" writeToFile:
        [[r folder] stringByAppendingPathComponent: @"ok.sh"] atomically: NO];
      [@"echo could not download x >&2\nexit 1\n" writeToFile:
        [[r folder] stringByAppendingPathComponent: @"bad.sh"] atomically: NO];
      [@"sleep 60\n" writeToFile:
        [[r folder] stringByAppendingPathComponent: @"slow.sh"] atomically: NO];

      PASS(run([[IMScript alloc] initWithResources: r name: @"ok.sh"], 0, lines) == nil,
        "a script that succeeds reports no error");
      PASS_EQUAL(lines, (@[ @"one", @"two" ]), "its output comes line by line");
      PASS_EQUAL(run([[IMScript alloc] initWithResources: r name: @"bad.sh"], 0,
                     [NSMutableArray array]),
        @"could not download x", "a failure gives upstream's complaint");
      NSDate *start = [NSDate date];
      PASS_EQUAL(run([[IMScript alloc] initWithResources: r name: @"slow.sh"], 0.5,
                     [NSMutableArray array]),
        @"Cancelled.", "cancel stops the script");
      PASS([[NSDate date] timeIntervalSinceDate: start] < 15,
        "cancel stops what the script started too");
      [[NSFileManager defaultManager] removeItemAtPath: support error: NULL];
    }
  return 0;
}
