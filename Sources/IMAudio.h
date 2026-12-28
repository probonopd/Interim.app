/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */

#ifndef IMAudio_h
#define IMAudio_h

#include "IMEffects.hpp"
#include "audio/AudioSink.hpp"
#include "audio/LockedAudioSink.hpp"
#include "audio/ResamplingAudioSink.hpp"

#include <atomic>
#include <thread>

/*
 * Plays what the focused Alto writes, on a thread of its own: ALSA on Linux,
 * OSS on the BSDs.  A machine without a usable device runs silently.
 */
class IMAudio {
public:
  IMAudio();
  ~IMAudio();
  IMAudio(const IMAudio &) = delete;
  IMAudio &operator=(const IMAudio &) = delete;

  /* Where the focused Alto writes its samples. */
  AudioSink *sink();
  void setMuted(bool muted);
  /* Whether the Alto made a sound since the last call. */
  bool heard() { return _heard.exchange(false); }
  /* A noise of the desk, heard even when the Alto is muted. */
  void play(IMEffects::Kind kind);

private:
  static constexpr int RATE = 48000;

  ResamplingAudioSink _resampler;
  LockedAudioSink     _locked;
  IMEffects           _effects;
  std::atomic<bool>   _muted;
  std::atomic<bool>   _heard{false};
  std::atomic<bool>   _stop;
  std::thread         _thread;

  void playThread();
};

#endif
