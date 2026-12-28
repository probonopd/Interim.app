/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */

#import "IMCatalogue.h"
#import "IMHelpText.h"

#include "Room.hpp"
#include "room/RoomCatalogue.hpp"
#include "Run.hpp"
#include "files/RunFolderFiles.hpp"
#include "help/HelpPage.hpp"

#include <map>
#include <memory>
#include <string>

static NSString *IMString(const std::string &s)
{
  return [NSString stringWithUTF8String: s.c_str()] ?: @"";
}

namespace {

/* Upstream's help is written for its own apps: it tells how to fetch the disks
   by hand, which this app does itself, and names phone gestures and keys.
   Pages of ours in the bundle's Help folder take their place. */
class HelpFiles : public RunFolder {
public:
  explicit HelpFiles(const std::string &folder) : files(folder) {}

  std::vector<std::string> fileNames() const override { return files.fileNames(); }

  std::string text(const std::string &name) const override
  {
    if (name == "shared/disks.html")
      {
        return "";
      }
    NSString *own = [[[[NSBundle mainBundle] resourcePath]
      stringByAppendingPathComponent: @"Help"]
      stringByAppendingPathComponent: [NSString stringWithUTF8String: name.c_str()]];
    NSString *text = [NSString stringWithContentsOfFile: own
                                               encoding: NSUTF8StringEncoding
                                                  error: NULL];
    return text != nil ? std::string([text UTF8String]) : files.text(name);
  }

private:
  const RunFolderFiles files;
};

}

@implementation IMDemo
@end

@implementation IMCatalogue
{
  NSString *resources;
  NSMutableArray *demos;
  NSMutableArray *problems;
  std::map<std::string, std::unique_ptr<Room>> rooms;
}

- (void) addFolder: (NSString *)folder room: (BOOL)isRoom
{
  std::string path = [[resources stringByAppendingPathComponent: folder]
                       fileSystemRepresentation];
  RunFolderFiles files(path);
  RoomCatalogue catalogue(&files);

  for (const std::string &problem : catalogue.problems())
    {
      [problems addObject: IMString(problem)];
    }
  for (int i = 0; i < catalogue.size(); i++)
    {
      const Room &room = catalogue.room(i);
      IMDemo *demo = [[IMDemo alloc] init];
      NSMutableArray *topics = [NSMutableArray array];
      NSMutableArray *packs = [NSMutableArray array];

      demo.identifier = [folder stringByAppendingPathComponent:
                                  IMString(catalogue.file(i))];
      demo.name = IMString(room.name());
      demo.summary = IMString(room.description());
      demo.featured = room.featured();
      demo.room = isRoom;
      for (const std::string &topic : room.topics())
        {
          [topics addObject: IMString(topic)];
        }
      demo.topics = topics;
      for (int m = 0; m < room.size(); m++)
        {
          const Run &run = room.machine(m).run();

          if (run.hasDrive0())
            {
              [packs addObject: IMString(run.drive0())];
            }
          if (run.hasDrive1())
            {
              [packs addObject: IMString(run.drive1())];
            }
          for (const std::string &trident : run.tridents())
            {
              /* "blank T-80" names a pack that is made in memory. */
              if (trident.compare(0, 6, "blank ") != 0)
                {
                  [packs addObject: IMString(trident)];
                }
            }
        }
      demo.packs = packs;
      if ([demo.identifier isEqualToString: @"runs/cable-diag.json"])
        {
          demo.summary = @"The diagnostics disk on an Ethernet cable that joins two "
            @"computers of a local network: open it on both and move a file "
            @"between them with FTP";
        }
      if (!room.screenshot().empty())
        {
          demo.screenshot = [resources stringByAppendingPathComponent:
                                         IMString(room.screenshot())];
        }
      rooms[[demo.identifier UTF8String]] = std::make_unique<Room>(room);
      [demos addObject: demo];
    }
}

- (instancetype) initWithResources: (NSString *)folder
{
  if ((self = [super init]) != nil)
    {
      resources = [folder copy];
      demos = [NSMutableArray array];
      problems = [NSMutableArray array];
      [self addFolder: @"rooms" room: YES];
      [self addFolder: @"runs" room: NO];
      [demos sortUsingComparator: ^NSComparisonResult(IMDemo *a, IMDemo *b) {
        if (a.featured != b.featured)
          {
            return a.featured ? NSOrderedAscending : NSOrderedDescending;
          }
        return [a.name localizedCaseInsensitiveCompare: b.name];
      }];
    }
  return self;
}

- (NSArray *) demos
{
  return demos;
}

- (NSArray *) problems
{
  return problems;
}

- (IMDemo *) demoWithIdentifier: (NSString *)identifier
{
  for (IMDemo *demo in demos)
    {
      if ([demo.identifier isEqualToString: identifier])
        {
          return demo;
        }
    }
  return nil;
}

- (NSString *) helpFolder
{
  return [resources stringByAppendingPathComponent: @"help"];
}

- (NSString *) interviewsForDemo: (IMDemo *)demo
{
  NSData *data = [NSData dataWithContentsOfFile: [[[NSBundle mainBundle]
    resourcePath] stringByAppendingPathComponent: @"Help/interviews.json"]];
  NSDictionary *all = data == nil ? nil
    : [NSJSONSerialization JSONObjectWithData: data options: 0 error: NULL];

  return IMInterviewsHTML([all objectForKey: demo.identifier]);
}

- (NSString *) helpHTMLForDemo: (IMDemo *)demo
{
  HelpFiles files([[self helpFolder] fileSystemRepresentation]);
  HelpPage page(&files);
  auto found = rooms.find([demo.identifier UTF8String]);

  if (found == rooms.end())
    {
      return nil;
    }
  try
    {
      NSString *html = IMString(page.of(*found->second,
                                        [demo.identifier UTF8String]));
      return [html stringByAppendingString: [self interviewsForDemo: demo]];
    }
  catch (const std::exception &e)
    {
      NSLog(@"Interim: help of %@: %s", demo.identifier, e.what());
      return nil;
    }
}

- (NSString *) usingInterimHTML
{
  HelpFiles files([[self helpFolder] fileSystemRepresentation]);
  HelpPage page(&files);

  try
    {
      return IMString(page.usingInterim());
    }
  catch (const std::exception &e)
    {
      NSLog(@"Interim: general help: %s", e.what());
      return nil;
    }
}
@end
