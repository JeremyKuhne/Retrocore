// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using SDL3;
using System.Runtime.InteropServices;
using Touki;

namespace Retrocore.Desktop;

/// <summary>
///  Plays a machine's 16-bit PCM through SDL3, opening the device for the first sound's rate and channels.
/// </summary>
internal sealed class SdlAudio : DisposableBase
{
    // More queued than this and the sound lags the picture: what is queued is dropped.
    private const double MaximumQueuedSeconds = 0.25;

    // The silence a stream starts with, and starts again with after running dry.
    private const double PrimeSeconds = 0.04;

    private IntPtr _stream;

    // The silence a stream starts with, at the open device's rate and channels.
    private byte[] _silence = [];
    private int _rate;
    private int _channels;
    private bool _started;
    private bool _failed;
    private float _volume = 0.5f;

    /// <summary>
    ///  Gets whether the device is open.
    /// </summary>
    internal bool IsOpen => _stream != IntPtr.Zero;

    /// <summary>
    ///  Gets the number of times the queue ran dry after sound started.
    /// </summary>
    internal int Underruns { get; private set; }

    /// <summary>
    ///  Gets or sets the volume, 0 to 1.
    /// </summary>
    internal float Volume
    {
        get => _volume;
        set
        {
            _volume = Math.Clamp(value, 0, 1);
            if (_stream != IntPtr.Zero) { SDL.SetAudioStreamGain(_stream, _volume); }
        }
    }

    /// <summary>
    ///  Queues the sound a machine's <see cref="IAudioOutput.Take(out PcmBlock)"/> gave.
    /// </summary>
    /// <param name="audio">The rate, channels and samples.</param>
    /// <param name="queueDepth">The optional smoke run's queue observations before each block.</param>
    internal void Queue(PcmBlock audio, SmokeSamples? queueDepth)
    {
        int rate = audio.Rate;
        int channels = audio.Channels;
        if (rate <= 0 || channels <= 0 || _failed) { return; }
        if (rate != _rate || channels != _channels) { Open(rate, channels); }
        if (_stream == IntPtr.Zero) { return; }

        int queued = SDL.GetAudioStreamQueued(_stream);
        if (queueDepth is not null && queued >= 0) { queueDepth.Add(1000.0 * queued / (rate * channels * 2)); }
        if (_started && queued == 0) { Underruns++; }
        if (queued > rate * channels * 2 * MaximumQueuedSeconds) { SDL.ClearAudioStream(_stream); }

        // A stream starts with a little silence, so the run thread's few milliseconds between batches never leave
        // the device with nothing to play.
        if (!_started || queued == 0)
        {
            SDL.PutAudioStreamData(_stream, _silence, _silence.Length);
        }

        ReadOnlySpan<byte> bytes = MemoryMarshal.AsBytes(audio.Samples);
        SDL.PutAudioStreamData(_stream, bytes, bytes.Length);
        _started = true;
    }

    /// <summary>
    ///  Drops queued sound, as when the speed changes.
    /// </summary>
    internal void Clear()
    {
        if (_stream != IntPtr.Zero) { SDL.ClearAudioStream(_stream); }
        _started = false;
    }

    private void Open(int rate, int channels)
    {
        Close();
        if (!SDL.InitSubSystem(SDL.InitFlags.Audio))
        {
            _failed = true;
            return;
        }

        SDL.AudioSpec spec = new() { Format = SDL.AudioFormat.AudioS16LE, Channels = channels, Freq = rate };
        _stream = SDL.OpenAudioDeviceStream(SDL.AudioDeviceDefaultPlayback, in spec, callback: null, IntPtr.Zero);
        if (_stream == IntPtr.Zero || !SDL.ResumeAudioStreamDevice(_stream))
        {
            _failed = true;
            Close();
            return;
        }

        _rate = rate;
        _channels = channels;
        _silence = new byte[(int)(rate * PrimeSeconds) * channels * 2];
        SDL.SetAudioStreamGain(_stream, _volume);
    }

    private void Close()
    {
        if (_stream != IntPtr.Zero) { SDL.DestroyAudioStream(_stream); }
        _stream = IntPtr.Zero;
        _started = false;
    }

    /// <inheritdoc/>
    protected override void Dispose(bool disposing)
    {
        if (disposing) { Close(); }
    }
}