// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Input;
using SDL3;
using System.Diagnostics;
using System.Runtime.InteropServices;
using Touki;

namespace Retrocore.Desktop;

/// <summary>
///  Plays a machine's 16-bit PCM through SDL3, opening the device before the machine makes sound.
/// </summary>
/// <param name="open">Opens a paused stream at the specified rate and channel count.</param>
internal sealed class SdlAudio(Func<int, int, IntPtr> open) : DisposableBase
{
    private const double MaximumQueuedMilliseconds = 250;

    private IntPtr _stream;
    private Task<IntPtr>? _opening;
    private AudioQueueFeedback _feedback;
    private int _rate;
    private int _channels;
    private bool _started;
    private bool _failed;
    private float _volume = 0.5f;

    /// <summary>
    ///  Creates a player for the default playback device.
    /// </summary>
    internal SdlAudio() : this(Open)
    {
    }

    /// <summary>
    ///  Opens or adopts the paused stream before a slice that can produce sound.
    /// </summary>
    /// <param name="rate">The sample frames per second.</param>
    /// <param name="channels">The number of channels.</param>
    /// <returns>The open to wait for outside the machine gate, or null when the machine can run.</returns>
    internal Task? Prepare(int rate, int channels)
    {
        if (_failed) { return null; }
        if (_opening is { } opening)
        {
            if (!opening.IsCompleted) { return opening; }
            _stream = opening.GetAwaiter().GetResult();
            _opening = null;
            if (_stream == IntPtr.Zero)
            {
                _failed = true;
                return null;
            }

            SDL.SetAudioStreamGain(_stream, _volume);
        }

        if (rate == _rate && channels == _channels) { return null; }
        BeginOpen(rate, channels);
        return _opening;
    }

    /// <summary>
    ///  Gets whether the device is open.
    /// </summary>
    internal bool IsOpen => _stream != IntPtr.Zero;

    /// <summary>
    ///  Gets the number of times no playable audio remained after sound started.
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
        if (_stream == IntPtr.Zero || rate != _rate || channels != _channels) { return; }

        int bytesPerSecond = rate * channels * sizeof(short);
        int queued = SDL.GetAudioStreamQueued(_stream);
        double queuedMilliseconds = 1000.0 * queued / bytesPerSecond;
        if (queued >= 0) { queueDepth?.Add(queuedMilliseconds); }
        if (_started && IsDry(_stream))
        {
            Underruns++;
            Pause();
        }

        if (queuedMilliseconds > MaximumQueuedMilliseconds)
        {
            Clear();
            queuedMilliseconds = 0;
        }

        ReadOnlySpan<byte> bytes = MemoryMarshal.AsBytes(audio.Samples);
        SDL.PutAudioStreamData(_stream, bytes, bytes.Length);
        if (!_started)
        {
            // Prime with the machine's PCM itself. After a stall the catch-up batch counts toward the reserve.
            if (queuedMilliseconds + 1000.0 * bytes.Length / bytesPerSecond >= AudioQueueFeedback.TargetMilliseconds)
            {
                if (SDL.ResumeAudioStreamDevice(_stream))
                {
                    _started = true;
                }
                else
                {
                    _failed = true;
                    Close();
                }
            }
        }
        else if (queued >= 0 && _feedback.Observe(Stopwatch.GetTimestamp(), queuedMilliseconds) is { } ratio)
        {
            SDL.SetAudioStreamFrequencyRatio(_stream, ratio);
        }
    }

    /// <summary>
    ///  Checks playable output: SDL's resampler can retain input frames with nothing left to play.
    /// </summary>
    /// <param name="stream">The open SDL audio stream.</param>
    /// <returns>Whether SDL reports no playable bytes.</returns>
    internal static bool IsDry(IntPtr stream) => SDL.GetAudioStreamAvailable(stream) == 0;

    /// <summary>
    ///  Drops queued sound, as when the speed changes.
    /// </summary>
    internal void Clear()
    {
        if (_stream != IntPtr.Zero)
        {
            Pause();
            SDL.ClearAudioStream(_stream);
        }
    }

    private void Pause()
    {
        if (_started)
        {
            SDL.PauseAudioStreamDevice(_stream);
            SDL.SetAudioStreamFrequencyRatio(_stream, 1);
            _started = false;
            _feedback = default;
        }
    }

    private void BeginOpen(int rate, int channels)
    {
        Pause();
        IntPtr previous = _stream;
        _stream = IntPtr.Zero;
        _rate = rate;
        _channels = channels;
        _opening = Task.Run(() =>
        {
            if (previous != IntPtr.Zero) { SDL.DestroyAudioStream(previous); }
            return open(rate, channels);
        });
    }

    private static IntPtr Open(int rate, int channels)
    {
        try
        {
            lock (SdlSubsystems.Gate)
            {
                SdlSubsystems.LeaveTimingToHost();
                if (!SDL.InitSubSystem(SDL.InitFlags.Audio)) { return IntPtr.Zero; }
            }

            SDL.AudioSpec spec = new() { Format = SDL.AudioFormat.AudioS16LE, Channels = channels, Freq = rate };
            return SDL.OpenAudioDeviceStream(SDL.AudioDeviceDefaultPlayback, in spec, callback: null, IntPtr.Zero);
        }
        catch (Exception exception) when (exception is DllNotFoundException or EntryPointNotFoundException)
        {
            return IntPtr.Zero;
        }
    }

    private void Close()
    {
        if (_stream != IntPtr.Zero) { SDL.DestroyAudioStream(_stream); }
        _stream = IntPtr.Zero;
        _started = false;
        _feedback = default;
    }

    /// <inheritdoc/>
    protected override void Dispose(bool disposing)
    {
        if (!disposing) { return; }
        if (_opening is { } opening)
        {
            // A stopped host no longer needs this stream. Clean it up even if the driver is still opening it.
            _ = opening.ContinueWith(static task =>
            {
                if (task.Result != IntPtr.Zero) { SDL.DestroyAudioStream(task.Result); }
            }, CancellationToken.None, TaskContinuationOptions.OnlyOnRanToCompletion, TaskScheduler.Default);

            _opening = null;
        }

        Close();
    }
}