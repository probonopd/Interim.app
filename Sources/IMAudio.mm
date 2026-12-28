/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */

#include "IMAudio.h"

#include <algorithm>
#include <cstdio>
#include <functional>

#ifdef __linux__
#include <alsa/asoundlib.h>
#else
#include <fcntl.h>
#include <sys/ioctl.h>
#include <sys/soundcard.h>
#include <unistd.h>
#endif

static constexpr int FRAMES = 512;

IMAudio::IMAudio()
  : _resampler(RATE), _locked(&_resampler), _effects(RATE), _muted(false),
    _stop(false), _thread([this] { playThread(); })
{
}

IMAudio::~IMAudio()
{
  _stop = true;
  _thread.join();
}

AudioSink *IMAudio::sink()
{
  return &_locked;
}

void IMAudio::setMuted(bool muted)
{
  _muted = muted;
}

void IMAudio::play(IMEffects::Kind kind)
{
  _effects.play(kind);
}

static void render(LockedAudioSink &source, IMEffects &effects, bool muted,
                   std::atomic<bool> &heard, short *out)
{
  float levels[FRAMES];

  source.render(levels, FRAMES);
  /* A speaker at rest holds one level. */
  if (std::adjacent_find(levels, levels + FRAMES, std::not_equal_to<float>())
      != levels + FRAMES)
    {
      heard = true;
    }
  for (int i = 0; i < FRAMES; i++)
    {
      float level = std::clamp((muted ? 0.0f : levels[i]) + effects.next(),
                               -1.0f, 1.0f);

      out[i] = static_cast<short>(level * 32767.0f);
    }
}

#ifdef __linux__

void IMAudio::playThread()
{
  snd_pcm_t *device = nullptr;
  short buffer[FRAMES];

  if (snd_pcm_open(&device, "default", SND_PCM_STREAM_PLAYBACK, 0) < 0)
    {
      std::fprintf(stderr, "Interim: no ALSA playback device, running silently\n");
      return;
    }
  if (snd_pcm_set_params(device, SND_PCM_FORMAT_S16, SND_PCM_ACCESS_RW_INTERLEAVED,
                         1, RATE, 1, 60000) < 0)
    {
      std::fprintf(stderr, "Interim: the ALSA device takes no 48 kHz mono audio\n");
      snd_pcm_close(device);
      return;
    }
  while (!_stop)
    {
      render(_locked, _effects, _muted, _heard, buffer);
      snd_pcm_sframes_t written = snd_pcm_writei(device, buffer, FRAMES);

      if (written < 0 && snd_pcm_recover(device, static_cast<int>(written), 1) < 0)
        {
          break;
        }
    }
  snd_pcm_close(device);
}

#else

void IMAudio::playThread()
{
  int device = open("/dev/dsp", O_WRONLY);
  int format = AFMT_S16_NE, channels = 1, rate = RATE;
  short buffer[FRAMES];

  if (device < 0)
    {
      std::fprintf(stderr, "Interim: cannot open /dev/dsp, running silently\n");
      return;
    }
  if (ioctl(device, SNDCTL_DSP_SETFMT, &format) < 0
      || ioctl(device, SNDCTL_DSP_CHANNELS, &channels) < 0
      || ioctl(device, SNDCTL_DSP_SPEED, &rate) < 0)
    {
      std::fprintf(stderr, "Interim: /dev/dsp takes no 48 kHz mono audio\n");
      close(device);
      return;
    }
  while (!_stop)
    {
      render(_locked, _effects, _muted, _heard, buffer);
      if (write(device, buffer, sizeof buffer) < 0)
        {
          break;
        }
    }
  close(device);
}

#endif
