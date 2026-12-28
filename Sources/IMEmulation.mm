/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */

#import "IMEmulation.h"

#include "IMAudio.h"
#include "Room.hpp"
#include "room/RoomCatalogue.hpp"
#include "Run.hpp"
#include "RunCommand.hpp"
#include "files/ROMFolderPROMs.hpp"
#include "files/RunFolderFiles.hpp"
#include "network/BroadcastInterface.hpp"
#include "HostAddress.hpp"
#include "network/UDPEncapsulation.hpp"
#include "printing/PrintedPagesPDF.hpp"
#include "room/LaneLocks.hpp"
#include "room/LaneTurns.hpp"
#include "room/RoomClock.hpp"
#include "room/RoomFocus.hpp"
#include "room/SteppedMachine.hpp"
#include "running/RunSession.hpp"
#include "running/SteadyRunClock.hpp"
#include "screen/ScreenRGBA.hpp"
#include "session/InterimSessionHost.hpp"
#include "session/PrintTray.hpp"
#include "session/SystemName.hpp"
#include "activity/AltoHardwareActivity.hpp"

#include <algorithm>
#include <atomic>
#include <chrono>
#include <cstring>
#include <random>
#include <map>
#include <memory>
#include <mutex>
#include <string>
#include <thread>
#include <vector>

/* The port of the Alto's Ethernet over UDP, as ContrAlto 2 uses. */
static const int CABLE_PORT = 42424;

/* Long enough for a program to show that it is doing something. */
static const NSTimeInterval REST_AFTER = 10;
static const double REST_SPEED = 0.01;

static NSString *IMString(const std::string &s)
{
  return [NSString stringWithUTF8String: s.c_str()] ?: @"";
}

@implementation IMCommand
@end

namespace {

class Host : public InterimSessionHost {
public:
  explicit Host(MillisClock *clock) : clock(clock), frames(0) {}

  double nowMillis() override { return clock->nowMillis(); }
  void showFrame() override { frames++; }
  void showSpeed(const Speed &speed) override { ratio = speed.realTimeRatio(); }
  void showActivity(const AltoHardwareActivity &activity, bool) override
  {
    for (int drive = 0; drive < 2; drive++)
      {
        const DiabloLights now = activity.lights(static_cast<DiskUnit>(drive));

        /* Kept until read, so that a short flash is not lost. */
        lights.loaded[drive] = now.isLoaded();
        lights.reading[drive] |= now.isReading();
        lights.writing[drive] |= now.isWriting();
        lights.seeking[drive] |= now.isSeeking();
        lights.cylinder[drive] = now.cylinder();
        busy = busy || now.isReading() || now.isWriting() || now.isSeeking();
      }
  }
  void showHalt(const std::string &reason, long long) override { halt = reason; }
  void pagePrinted(const PrintTray &) override { busy = true; }

  MillisClock *const clock;
  /* Written by the lane's thread while it holds the lane's lock. */
  unsigned long frames;
  double ratio = 0;
  std::string halt;
  IMLights lights = {};
  bool busy = false;
};

/* A clock that can run faster than the computer's.  The emulator owes the
   Altos the cycles of the time that went by, so they run faster with it.  It
   is changed only while every lane is locked. */
class ScaledClock : public MillisClock {
public:
  explicit ScaledClock(MillisClock *host) : host(host) {}

  double nowMillis() override { return base + (host->nowMillis() - since) * factor; }

  void setFactor(double wanted)
  {
    const double now = host->nowMillis();

    base += (now - since) * factor;
    since = now;
    factor = wanted;
  }

  MillisClock *const host;
  std::atomic<double> factor{1};

private:
  double since = 0, base = 0;
};

class Machine : public SteppedMachine {
public:
  Machine(const Run &run, const std::string &restricted, MillisClock *clock)
    : run(run),
      host(clock),
      proms(restricted + "/contralto2/ROM",
            SystemName::named(run.systemName()).promFolder()),
      session(run, &proms, restricted, &host),
      rgba(session.session()->screen()),
      painted(0)
  {
  }

  void step() override { session.session()->step(); }
  bool isHalted() const override { return session.session()->isHalted(); }

  const Run run;
  Host host;
  ROMFolderPROMs proms;
  RunSession session;
  ScreenRGBA rgba;
  unsigned long painted;
};

class Altos {
public:
  Altos(const Room &room, const std::string &restricted,
        const std::string &interface, const std::string &station)
    : scaled(&steady),
      clock(&scaled),
      locks(static_cast<int>(room.lanes().size())),
      running(true)
  {
    const bool onCable = room.size() == 1 && room.machine(0).run().isOnUDPCable();

    for (int i = 0; i < room.size(); i++)
      {
        const Run &run = room.machine(i).run();

        if (onCable)
          {
            machines.push_back(std::make_unique<Machine>(
              run.onHostAddress(stationFor(station)), restricted, &clock));
          }
        else
          {
            machines.push_back(std::make_unique<Machine>(run, restricted, &clock));
          }
      }
    if (onCable)
      {
        const BroadcastInterface chosen = BroadcastInterface::onThisMachine(interface);

        cable = std::make_unique<UDPEncapsulation>(CABLE_PORT, chosen.address(),
                                                   chosen.broadcast(), CABLE_PORT);
        machines[0]->session.session()->plugIntoCable(cable.get());
      }

    std::vector<FocusableMachine *> focusable;
    for (const auto &machine : machines)
      {
        focusable.push_back(machine->session.session());
      }
    focus = std::make_unique<RoomFocus>(focusable, audio.sink());
    focus->focus(0);

    for (const RoomLane &lane : room.lanes())
      {
        std::vector<SteppedMachine *> stepped;
        std::vector<CycledMachine *> cycled;

        for (int i = 0; i < lane.size(); i++)
          {
            Machine *machine = machines[static_cast<size_t>(lane.machine(i))].get();

            stepped.push_back(machine);
            cycled.push_back(machine->session.session());
            laneOf[machine] = turns.size();
          }
        turns.push_back(std::make_unique<LaneTurns>(lane, stepped, cycled, &clock));
      }
    for (size_t lane = 0; lane < turns.size(); lane++)
      {
        threads.emplace_back([this, lane] { play(lane); });
      }
  }

  ~Altos()
  {
    running = false;
    for (std::thread &thread : threads)
      {
        thread.join();
      }
  }

  LaneLock &lockOf(const Machine *machine)
  {
    return *locks.lane(static_cast<int>(laneOf.at(machine)));
  }

  SteadyRunClock steady;
  ScaledClock scaled;
  RoomClock clock;
  IMAudio audio;
  std::vector<std::unique_ptr<Machine>> machines;
  std::unique_ptr<UDPEncapsulation> cable;
  std::unique_ptr<RoomFocus> focus;
  std::vector<std::unique_ptr<LaneTurns>> turns;
  std::map<const Machine *, size_t> laneOf;
  LaneLocks locks;
  std::vector<std::thread> threads;
  std::atomic<bool> running;

private:
  /* Two Altos on one cable must not share a number, so an unset one is
     random. */
  static int stationFor(const std::string &station)
  {
    if (HostAddress::isHostAddress(station))
      {
        return HostAddress::of(station);
      }
    std::random_device random;

    return HostAddress::FIRST
      + static_cast<int>(random() % (HostAddress::LAST - HostAddress::FIRST + 1));
  }

  void play(size_t lane)
  {
    auto next = std::chrono::steady_clock::now();

    while (running)
      {
        {
          std::lock_guard<LaneLock> turn(*locks.lane(static_cast<int>(lane)));

          if (!clock.isPaused())
            {
              turns[lane]->step();
            }
        }
        /* The pacer only owes the cycles of the time that went by.  A lane
           that is behind starts its next step at once. */
        /* A step is at most 50 ms of the Alto's time, so a faster clock needs
           steps more often. */
        const double factor = scaled.factor;
        /* A resting Alto has little to do, so it is woken less often. */
        const auto period = std::chrono::microseconds(factor < 1 ? 100000
          : static_cast<int>(10000 / std::max(1.0, factor / 4)));

        next = std::max(next + period, std::chrono::steady_clock::now());
        std::this_thread::sleep_until(next);
      }
  }
};

}

@implementation IMEmulation
{
  std::unique_ptr<Altos> altos;
  std::unique_ptr<Room> room;
  NSUInteger focused;
  BOOL paused;
  unsigned keysetBits, mouseBits;
  NSMutableIndexSet *keys;
  BOOL muted;
  double speed;
  NSTimeInterval stirred;
  BOOL resting;
}

- (instancetype) initWithResources: (NSString *)resources
                        restricted: (NSString *)restricted
                        identifier: (NSString *)identifier
                         interface: (NSString *)interface
                           station: (NSString *)station
                             error: (NSString **)error
{
  if ((self = [super init]) == nil)
    {
      return nil;
    }
  stirred = [NSDate timeIntervalSinceReferenceDate];
  NSString *folder = [identifier stringByDeletingLastPathComponent];
  std::string file = [[identifier lastPathComponent] UTF8String];
  std::string path = [[resources stringByAppendingPathComponent: folder]
                       fileSystemRepresentation];

  try
    {
      RunFolderFiles files(path);
      RoomCatalogue catalogue(&files);

      for (int i = 0; i < catalogue.size(); i++)
        {
          if (catalogue.file(i) == file)
            {
              room = std::make_unique<Room>(catalogue.room(i));
              break;
            }
        }
      if (room == nullptr)
        {
          if (error != NULL)
            {
              *error = [NSString stringWithFormat: @"There is no demo %@.", identifier];
            }
          return nil;
        }
      altos = std::make_unique<Altos>(*room,
                                      [restricted fileSystemRepresentation],
                                      [interface ?: @"" UTF8String],
                                      [station ?: @"" UTF8String]);
    }
  catch (const std::exception &e)
    {
      if (error != NULL)
        {
          *error = IMString(e.what());
        }
      return nil;
    }
  return self;
}

- (void) stop
{
  altos.reset();
}

- (NSUInteger) machineCount
{
  return room->size();
}

- (NSString *) labelOfMachine: (NSUInteger)machine
{
  return IMString(room->machine((int)machine).label());
}

- (NSArray *) commandsOfMachine: (NSUInteger)machine
{
  NSMutableArray *commands = [NSMutableArray array];

  for (const RunCommand &command : room->machine((int)machine).run().commands())
    {
      IMCommand *c = [[IMCommand alloc] init];

      c.label = IMString(command.label());
      c.text = IMString(command.text());
      [commands addObject: c];
    }
  return commands;
}

- (NSUInteger) focusedMachine
{
  return focused;
}

- (void) focusMachine: (NSUInteger)machine
{
  [self stir];
  if (altos != nullptr && machine < [self machineCount] && machine != focused)
    {
      std::lock_guard<RoomLock> lock(altos->locks);

      altos->focus->focus((int)machine);
      focused = machine;
    }
}

- (void) setPaused: (BOOL)pause
{
  [self stir];
  if (altos == nullptr || pause == paused)
    {
      return;
    }
  std::lock_guard<RoomLock> lock(altos->locks);

  paused = pause;
  if (pause)
    {
      altos->clock.pause();
      altos->focus->pause();
    }
  else
    {
      altos->focus->resume();
      altos->clock.resume();
    }
}

- (BOOL) paused
{
  return paused;
}

- (void) setMuted: (BOOL)mute
{
  muted = mute;
  if (altos != nullptr)
    {
      altos->audio.setMuted(muted || [self speed] != 1);
    }
}

- (void) setSpeed: (double)factor
{
  [self stir];
  speed = factor;
  if (altos != nullptr)
    {
      std::lock_guard<RoomLock> lock(altos->locks);

      altos->scaled.setFactor(factor);
    }
  [self setMuted: muted];
}

- (double) speed
{
  return speed > 0 ? speed : 1;
}

- (BOOL) resting
{
  return resting;
}

- (void) stir
{
  stirred = [NSDate timeIntervalSinceReferenceDate];
  if (resting && altos != nullptr)
    {
      std::lock_guard<RoomLock> lock(altos->locks);

      altos->scaled.setFactor([self speed]);
      resting = NO;
    }
}

- (void) restIfQuiet: (BOOL)allowed
{
  if (altos == nullptr)
    {
      return;
    }
  BOOL busy = altos->audio.heard();

  for (const auto &machine : altos->machines)
    {
      std::lock_guard<LaneLock> lock(altos->lockOf(machine.get()));

      busy = busy || machine->host.busy;
      machine->host.busy = false;
    }
  if (busy || !allowed || paused || altos->cable != nullptr || [self speed] != 1)
    {
      [self stir];
    }
  else if (!resting
           && [NSDate timeIntervalSinceReferenceDate] - stirred >= REST_AFTER)
    {
      std::lock_guard<RoomLock> lock(altos->locks);

      altos->scaled.setFactor(REST_SPEED);
      resting = YES;
    }
}

- (void) altoKey: (int)key down: (BOOL)down
{
  [self stir];
  if (altos == nullptr)
    {
      return;
    }
  std::lock_guard<RoomLock> lock(altos->locks);
  InputPacer *pacer = altos->focus->input()->pacer();

  if (keys == nil)
    {
      keys = [NSMutableIndexSet indexSet];
    }
  if (down)
    {
      [keys addIndex: key];
    }
  else
    {
      [keys removeIndex: key];
    }
  if (down)
    {
      pacer->keyDown(static_cast<AltoKey>(key));
    }
  else
    {
      pacer->keyUp(static_cast<AltoKey>(key));
    }
}

- (void) keysetKey: (int)key down: (BOOL)down
{
  [self stir];
  if (altos == nullptr)
    {
      return;
    }
  std::lock_guard<RoomLock> lock(altos->locks);
  InputPacer *pacer = altos->focus->input()->pacer();

  keysetBits = down ? keysetBits | (1u << key) : keysetBits & ~(1u << key);
  if (down)
    {
      pacer->keysetKeyDown(static_cast<KeysetKey>(key));
    }
  else
    {
      pacer->keysetKeyUp(static_cast<KeysetKey>(key));
    }
}

- (void) mouseButton: (int)button down: (BOOL)down
{
  [self stir];
  if (altos == nullptr)
    {
      return;
    }
  std::lock_guard<RoomLock> lock(altos->locks);
  InputPacer *pacer = altos->focus->input()->pacer();

  mouseBits = down ? mouseBits | (1u << button) : mouseBits & ~(1u << button);
  if (down)
    {
      pacer->mouseButtonDown(static_cast<MouseButton>(button));
    }
  else
    {
      pacer->mouseButtonUp(static_cast<MouseButton>(button));
    }
}

- (void) moveMouseToX: (int)x y: (int)y
{
  [self stir];
  if (altos != nullptr)
    {
      std::lock_guard<RoomLock> lock(altos->locks);

      altos->focus->pointer()->moveTo(x, y);
    }
}

- (void) releaseAll
{
  if (altos != nullptr)
    {
      std::lock_guard<RoomLock> lock(altos->locks);

      altos->focus->input()->pacer()->releaseAll();
    }
  keysetBits = mouseBits = 0;
  [keys removeAllIndexes];
}

- (unsigned) keysetHeld
{
  return keysetBits;
}

- (unsigned) mouseHeld
{
  return mouseBits;
}

- (BOOL) isKeyHeld: (int)key
{
  return [keys containsIndex: key];
}

- (IMLights) lightsOfMachine: (NSUInteger)machine
{
  IMLights lights = {};

  if (altos != nullptr)
    {
      Machine *m = altos->machines[machine].get();
      std::lock_guard<LaneLock> lock(altos->lockOf(m));

      lights = m->host.lights;
      for (int drive = 0; drive < 2; drive++)
        {
          m->host.lights.reading[drive] = NO;
          m->host.lights.writing[drive] = NO;
          m->host.lights.seeking[drive] = NO;
        }
    }
  return lights;
}

- (void) playNoise: (IMNoise)noise
{
  if (altos != nullptr
      && [[NSUserDefaults standardUserDefaults] boolForKey: @"IMDeskSounds"])
    {
      altos->audio.play(static_cast<IMEffects::Kind>(noise));
    }
}

- (void) typeText: (NSString *)text
{
  [self stir];
  if (altos != nullptr)
    {
      std::lock_guard<RoomLock> lock(altos->locks);

      altos->focus->paste([text UTF8String]);
    }
}

- (BOOL) isOff: (NSUInteger)machine
{
  if (altos == nullptr)
    {
      return YES;
    }
  Machine *m = altos->machines[machine].get();
  std::lock_guard<LaneLock> lock(altos->lockOf(m));

  return m->session.session()->isOff();
}

- (void) setPowerOfFocused: (BOOL)on
{
  [self stir];
  if (altos == nullptr)
    {
      return;
    }
  Machine *m = altos->machines[focused].get();
  std::lock_guard<LaneLock> lock(altos->lockOf(m));

  if (on)
    {
      m->host.halt.clear();
      m->session.session()->powerOn();
    }
  else
    {
      m->session.session()->powerOff();
      m->painted = 0;
      m->host.frames++;
    }
}

- (BOOL) copyScreenOfMachine: (NSUInteger)machine into: (unsigned char *)bytes
{
  if (altos == nullptr)
    {
      return NO;
    }
  Machine *m = altos->machines[machine].get();
  std::lock_guard<LaneLock> lock(altos->lockOf(m));

  if (m->painted == m->host.frames && m->painted != 0)
    {
      return NO;
    }
  m->painted = m->host.frames;
  m->rgba.paint();
  std::memcpy(bytes, m->rgba.bytes(), static_cast<size_t>(m->rgba.byteCount()));
  return YES;
}

- (NSString *) haltReasonOfMachine: (NSUInteger)machine
{
  if (altos == nullptr)
    {
      return nil;
    }
  Machine *m = altos->machines[machine].get();
  std::lock_guard<LaneLock> lock(altos->lockOf(m));

  return m->host.halt.empty() ? nil : IMString(m->host.halt);
}

- (double) measuredSpeedOfMachine: (NSUInteger)machine
{
  if (altos == nullptr)
    {
      return 0;
    }
  Machine *m = altos->machines[machine].get();
  std::lock_guard<LaneLock> lock(altos->lockOf(m));

  return m->host.ratio * [self speed];
}

- (NSUInteger) printedPages
{
  if (altos == nullptr)
    {
      return 0;
    }
  std::lock_guard<RoomLock> lock(altos->locks);
  NSUInteger pages = 0;

  for (const auto &machine : altos->machines)
    {
      pages += machine->session.session()->printTray().pages();
    }
  return pages;
}

- (NSData *) printedPagesPDF
{
  if (altos == nullptr)
    {
      return nil;
    }
  std::lock_guard<RoomLock> lock(altos->locks);
  std::vector<const PrintedPage *> sheets;

  for (const auto &machine : altos->machines)
    {
      for (const PrintedPage *page :
             machine->session.session()->printTray().sheetsPrintedBy(machine->run))
        {
          sheets.push_back(page);
        }
    }
  const std::vector<unsigned char> pdf = PrintedPagesPDF::encode(sheets);

  return [NSData dataWithBytes: pdf.data() length: pdf.size()];
}
@end
