/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */

#import <Foundation/Foundation.h>

/* The points of the screen of one Alto. */
#define IM_ALTO_WIDTH 606
#define IM_ALTO_HEIGHT 808

/* A command upstream offers to type for one Alto. */
@interface IMCommand : NSObject
@property (copy) NSString *label;
@property (copy) NSString *text;
@end

/* The noises of the desk. */
typedef NS_ENUM(NSInteger, IMNoise) {
  IMNoiseKey,
  IMNoiseButton,
  IMNoisePaddle,
  IMNoisePower,
  IMNoiseSeek
};

/* The lamps of the two disk drives of one Alto. */
typedef struct {
  BOOL loaded[2], reading[2], writing[2], seeking[2];
  int cylinder[2];
} IMLights;

/*
 * The Altos of one demo, running on threads of their own.  All methods are to
 * be called from the main thread.  Input goes to the focused Alto.
 */
@interface IMEmulation : NSObject
/* "resources" holds runs, rooms and help; "restricted" the PROMs and packs.
   "station" is the Ethernet host address of an Alto on the network cable, in
   octal, empty for a random one.  On failure, nil and a reason. */
- (instancetype) initWithResources: (NSString *)resources
                        restricted: (NSString *)restricted
                        identifier: (NSString *)identifier
                         interface: (NSString *)interface
                           station: (NSString *)station
                             error: (NSString **)error;
- (void) stop;
- (NSUInteger) machineCount;
- (NSString *) labelOfMachine: (NSUInteger)machine;
- (NSArray *) commandsOfMachine: (NSUInteger)machine;
- (NSUInteger) focusedMachine;
- (void) focusMachine: (NSUInteger)machine;

- (void) setPaused: (BOOL)paused;
- (BOOL) paused;
- (void) setMuted: (BOOL)muted;
/* 1 is a real Alto.  The Altos' sound is only heard at 1.  A computer that
   cannot keep up runs them as fast as it can. */
- (void) setSpeed: (double)factor;
- (double) speed;

/* An Alto that shows no sign of life is run at a hundredth of its speed, which
   costs a hundredth of the processor time.  Input, a changed screen, disk
   activity, printing or sound wake it.  One that computes for long without any
   of these is slowed as well, until touched. */
- (void) stir;
/* To be called often.  Never slows an Alto that is not allowed to rest, is on
   the network cable or runs at another speed than a real one. */
- (void) restIfQuiet: (BOOL)allowed;
- (BOOL) resting;

- (void) altoKey: (int)key down: (BOOL)down;
- (void) keysetKey: (int)key down: (BOOL)down;
/* 0 RED, 1 BLUE, 2 YELLOW, as AltoKey's MouseButton. */
- (void) mouseButton: (int)button down: (BOOL)down;
/* Screen points of the focused Alto, origin top left. */
- (void) moveMouseToX: (int)x y: (int)y;
- (void) releaseAll;
/* What is held down, however it was pressed: bits 0 to 4 of the keyset, and
   bit 0 RED, 1 BLUE, 2 YELLOW of the mouse. */
- (unsigned) keysetHeld;
- (unsigned) mouseHeld;
- (BOOL) isKeyHeld: (int)key;
/* What the drives did since the last call. */
- (IMLights) lightsOfMachine: (NSUInteger)machine;
- (void) playNoise: (IMNoise)noise;
- (void) typeText: (NSString *)text;

- (BOOL) isOff: (NSUInteger)machine;
- (void) setPowerOfFocused: (BOOL)on;

/* Fills width * height * 4 bytes of RGBA.  NO when the screen has not
   changed since the last call. */
- (BOOL) copyScreenOfMachine: (NSUInteger)machine into: (unsigned char *)bytes;
/* nil, or why the machine halted. */
- (NSString *) haltReasonOfMachine: (NSUInteger)machine;
/* How fast it really ran, 1 being a real Alto; 0 while not yet measured. */
- (double) measuredSpeedOfMachine: (NSUInteger)machine;
- (NSUInteger) printedPages;
- (NSData *) printedPagesPDF;
@end
