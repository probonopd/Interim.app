/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */

#import "IMResources.h"

#include <errno.h>
#include <fcntl.h>
#include <signal.h>
#include <spawn.h>
#include <string.h>
#include <sys/wait.h>
#include <unistd.h>

extern char **environ;

static NSString *const IMErrorDomain = @"io.github.gershwin-desktop.Interim";

/* Packs that upstream makes on an emulated Alto, as no site has them. */
static NSDictionary *IMBuiltPacks(void)
{
  return @{ @"ivy.dsk300": @"build-ivy-pack.sh",
            @"tex.dsk44": @"build-tex-pack.sh",
            @"mockingbird.dsk44": @"build-mockingbird-pack.sh",
            @"straw.dsk44": @"build-straw-pack.sh",
            @"beads.dsk44": @"build-beads-pack.sh",
            @"shazam.dsk": @"build-shazam-pack.sh",
            @"poplar.dsk44": @"build-poplar-pack.sh" };
}

static NSString *IMOnPath(NSString *command)
{
  NSString *path = [[[NSProcessInfo processInfo] environment] objectForKey: @"PATH"]
    ?: @"/usr/local/bin:/usr/bin:/bin";

  for (NSString *folder in [path componentsSeparatedByString: @":"])
    {
      NSString *file = [folder stringByAppendingPathComponent: command];

      if ([[NSFileManager defaultManager] isExecutableFileAtPath: file])
        {
          return file;
        }
    }
  return nil;
}

@implementation IMResources
{
  NSString *bundled;
  NSString *support;
}

- (instancetype) initWithBundled: (NSString *)source support: (NSString *)folder
{
  if ((self = [super init]) != nil)
    {
      bundled = [source copy];
      support = [folder copy];
    }
  return self;
}

- (NSString *) folder
{
  return [support stringByAppendingPathComponent: @"Upstream"];
}

- (NSString *) resources
{
  return [[self folder] stringByAppendingPathComponent: @"resources"];
}

- (NSString *) restricted
{
  return [[self resources] stringByAppendingPathComponent: @"restricted"];
}

- (NSString *) logFile
{
  return [support stringByAppendingPathComponent: @"download.log"];
}

/* Replaces "target" with a copy of "source". */
static BOOL IMReplace(NSString *source, NSString *target, NSError **error)
{
  NSFileManager *files = [NSFileManager defaultManager];

  if ([files fileExistsAtPath: target]
      && ![files removeItemAtPath: target error: error])
    {
      return NO;
    }
  return [files copyItemAtPath: source toPath: target error: error];
}

- (BOOL) prepare: (NSError **)error
{
  NSFileManager *files = [NSFileManager defaultManager];
  NSString *wanted = [NSString stringWithContentsOfFile:
    [bundled stringByAppendingPathComponent: @"VERSION"]
    encoding: NSUTF8StringEncoding error: error];
  NSString *stamp = [[self folder] stringByAppendingPathComponent: @"VERSION"];
  NSString *have = [NSString stringWithContentsOfFile: stamp
    encoding: NSUTF8StringEncoding error: NULL];

  if (wanted == nil)
    {
      return NO;
    }
  if ([wanted isEqualToString: have])
    {
      return YES;
    }
  if (![files createDirectoryAtPath: [self resources]
         withIntermediateDirectories: YES attributes: nil error: error])
    {
      return NO;
    }
  for (NSString *name in [files contentsOfDirectoryAtPath: bundled error: error])
    {
      NSString *source = [bundled stringByAppendingPathComponent: name];
      NSString *target = [[self folder] stringByAppendingPathComponent: name];

      if ([name isEqualToString: @"VERSION"])
        {
          continue;
        }
      if ([name isEqualToString: @"resources"])
        {
          /* restricted, gpl and .cache hold what was downloaded. */
          for (NSString *sub in [files contentsOfDirectoryAtPath: source error: error])
            {
              if (!IMReplace([source stringByAppendingPathComponent: sub],
                             [target stringByAppendingPathComponent: sub], error))
                {
                  return NO;
                }
            }
          continue;
        }
      if (!IMReplace(source, target, error))
        {
          return NO;
        }
    }
  return [wanted writeToFile: stamp atomically: YES
                    encoding: NSUTF8StringEncoding error: error];
}

- (NSArray *) missingForPacks: (NSArray *)packs
{
  NSFileManager *files = [NSFileManager defaultManager];
  NSMutableArray *missing = [NSMutableArray array];
  NSString *roms = [[self restricted] stringByAppendingPathComponent: @"contralto2/ROM"];

  if (![files fileExistsAtPath: roms])
    {
      [missing addObject: @"contralto2/ROM"];
    }
  for (NSString *pack in packs)
    {
      NSString *path = [[self restricted] stringByAppendingPathComponent: pack];

      if (![files fileExistsAtPath: path] && ![missing containsObject: pack])
        {
          [missing addObject: pack];
        }
    }
  return missing;
}

+ (NSArray *) buildScriptsForPacks: (NSArray *)packs
{
  NSMutableArray *scripts = [NSMutableArray array];

  for (NSString *pack in packs)
    {
      NSString *script = [IMBuiltPacks() objectForKey: [pack lastPathComponent]];

      if (script != nil && ![scripts containsObject: script])
        {
          [scripts addObject: script];
        }
    }
  return scripts;
}

+ (NSArray *) missingCommandsForBuilding: (BOOL)building
{
  NSArray *needed = @[ @"bash", @"git", @"curl", @"unzip", @"uncompress",
                       @"gunzip", @"perl", @"patch", @"shasum", @"awk", @"cc" ];
  NSMutableArray *missing = [NSMutableArray array];

  for (NSString *command in [needed arrayByAddingObjectsFromArray:
                              building ? @[ @"make", @"clang++" ] : @[]])
    {
      if (IMOnPath(command) == nil)
        {
          [missing addObject: command];
        }
    }
  return missing;
}

- (BOOL) removeDownloads: (NSError **)error
{
  NSFileManager *files = [NSFileManager defaultManager];

  for (NSString *name in @[ @"restricted", @"gpl", @".cache" ])
    {
      NSString *path = [[self resources] stringByAppendingPathComponent: name];

      if ([files fileExistsAtPath: path] && ![files removeItemAtPath: path error: error])
        {
          return NO;
        }
    }
  return YES;
}

- (unsigned long long) downloadedBytes
{
  NSFileManager *files = [NSFileManager defaultManager];
  unsigned long long bytes = 0;

  for (NSString *name in @[ @"restricted", @"gpl", @".cache" ])
    {
      NSString *root = [[self resources] stringByAppendingPathComponent: name];
      NSDirectoryEnumerator *walk = [files enumeratorAtPath: root];
      NSString *item;

      while ((item = [walk nextObject]) != nil)
        {
          NSDictionary *attributes = [walk fileAttributes];

          if ([[attributes fileType] isEqualToString: NSFileTypeRegular])
            {
              bytes += [attributes fileSize];
            }
        }
    }
  return bytes;
}
@end

@implementation IMScript
{
  IMResources *resources;
  NSString *name;
  pid_t child;
  BOOL cancelled;
}

- (instancetype) initWithResources: (IMResources *)r name: (NSString *)script
{
  if ((self = [super init]) != nil)
    {
      resources = r;
      name = [script copy];
    }
  return self;
}

- (BOOL) start: (void (^)(NSString *line))output done: (void (^)(NSString *error))done
{
  int pipes[2];
  posix_spawn_file_actions_t actions;
  posix_spawnattr_t attributes;
  NSString *bash = IMOnPath(@"bash");
  NSString *script = [[resources folder] stringByAppendingPathComponent: name];
  NSMutableDictionary *environment =
    [[[NSProcessInfo processInfo] environment] mutableCopy];
  int status;

  if (bash == nil || pipe(pipes) != 0)
    {
      return NO;
    }
  /* Upstream builds with libc++ on Linux, the Gershwin toolchain has
     libstdc++.  The tools only need to build here. */
  [environment setObject: @"-j4 STDLIB=" forKey: @"MAKEFLAGS"];
  [environment setObject: @"C" forKey: @"LC_ALL"];

  NSUInteger count = [environment count], i = 0;
  char **envp = calloc(count + 1, sizeof(char *));
  for (NSString *key in environment)
    {
      envp[i++] = strdup([[NSString stringWithFormat: @"%@=%@", key,
                            [environment objectForKey: key]] UTF8String]);
    }
  char *argv[] = { (char *)[bash fileSystemRepresentation],
                   (char *)[script fileSystemRepresentation], NULL };

  posix_spawn_file_actions_init(&actions);
  posix_spawn_file_actions_addopen(&actions, 0, "/dev/null", O_RDONLY, 0);
  posix_spawn_file_actions_adddup2(&actions, pipes[1], 1);
  posix_spawn_file_actions_adddup2(&actions, pipes[1], 2);
  posix_spawn_file_actions_addclose(&actions, pipes[0]);
  posix_spawn_file_actions_addclose(&actions, pipes[1]);
  posix_spawnattr_init(&attributes);
  posix_spawnattr_setpgroup(&attributes, 0);
  posix_spawnattr_setflags(&attributes, POSIX_SPAWN_SETPGROUP);
  status = posix_spawn(&child, argv[0], &actions, &attributes, argv, envp);
  posix_spawn_file_actions_destroy(&actions);
  posix_spawnattr_destroy(&attributes);
  for (i = 0; i < count; i++)
    {
      free(envp[i]);
    }
  free(envp);
  close(pipes[1]);
  if (status != 0)
    {
      NSLog(@"Interim: cannot start %@: %s", name, strerror(status));
      close(pipes[0]);
      return NO;
    }

  int input = pipes[0];
  pid_t pid = child;
  [NSThread detachNewThreadWithBlock: ^{
    @autoreleasepool
      {
        [self follow: input pid: pid output: output done: done];
      }
  }];
  return YES;
}

/* Runs on a thread of its own until the script and its pipe end. */
- (void) follow: (int)input pid: (pid_t)pid
         output: (void (^)(NSString *))output done: (void (^)(NSString *))done
{
  NSMutableData *pending = [NSMutableData data];
  NSMutableArray *complaints = [NSMutableArray array];
  NSString *logPath = [resources logFile];
  [[NSData data] writeToFile: logPath atomically: NO];
  NSFileHandle *log = [NSFileHandle fileHandleForWritingAtPath: logPath];
  char buffer[4096];
  ssize_t length;
  int status = 0;

  while ((length = read(input, buffer, sizeof buffer)) > 0
         || (length < 0 && errno == EINTR))
    {
      if (length <= 0)
        {
          continue;
        }
      [log writeData: [NSData dataWithBytes: buffer length: length]];
      [pending appendBytes: buffer length: length];

      const char *bytes = [pending bytes];
      NSUInteger start = 0;
      for (NSUInteger i = 0; i < [pending length]; i++)
        {
          if (bytes[i] != '\n' && bytes[i] != '\r')
            {
              continue;
            }
          NSString *line = [[NSString alloc] initWithBytes: bytes + start
                                                    length: i - start
                                                  encoding: NSUTF8StringEncoding];
          start = i + 1;
          if ([line length] == 0)
            {
              continue;
            }
          if ([line rangeOfString: @"could not"].location != NSNotFound
              || [line rangeOfString: @"pinned"].location != NSNotFound
              || [line rangeOfString: @"rror"].location != NSNotFound)
            {
              [complaints addObject: line];
              if ([complaints count] > 6)
                {
                  [complaints removeObjectAtIndex: 0];
                }
            }
          dispatch_async(dispatch_get_main_queue(), ^{ output(line); });
        }
      [pending replaceBytesInRange: NSMakeRange(0, start) withBytes: NULL length: 0];
    }
  close(input);
  [log closeFile];
  while (waitpid(pid, &status, 0) < 0 && errno == EINTR)
    {
    }

  NSString *error = nil;
  if (cancelled)
    {
      error = @"Cancelled.";
    }
  else if (!WIFEXITED(status) || WEXITSTATUS(status) != 0)
    {
      error = [complaints count] > 0
        ? [complaints componentsJoinedByString: @"\n"]
        : [NSString stringWithFormat: @"%@ failed; see the log.", name];
    }
  dispatch_async(dispatch_get_main_queue(), ^{ done(error); });
}

- (void) cancel
{
  cancelled = YES;
  if (child > 0)
    {
      kill(-child, SIGTERM);
    }
}
@end
