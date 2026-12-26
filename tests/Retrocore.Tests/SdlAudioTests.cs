// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Desktop;
using SDL3;
using System.Collections.Concurrent;
using System.Diagnostics;

namespace Retrocore.Tests;

/// <summary>
///  Checks playback correction without a physical sound device.
/// </summary>
[TestClass]
public sealed class SdlAudioTests
{
    /// <summary>
    ///  A new format supersedes a pending open before any PCM is queued.
    /// </summary>
    [TestMethod]
    public void DoesNotUseAnObsoleteFormat()
    {
        ConcurrentQueue<(int Rate, int Channels)> opened = new();
        IntPtr playback = IntPtr.Zero;
        using SdlAudio audio = new((rate, channels) =>
        {
            opened.Enqueue((rate, channels));
            SDL.AudioSpec spec = new() { Format = SDL.AudioFormat.AudioS16LE, Channels = channels, Freq = rate };
            playback = SDL.CreateAudioStream(in spec, in spec);
            return playback;
        })
        {
            Volume = 1,
        };

        (audio.Prepare(44100, 1)?.Wait(TimeSpan.FromSeconds(30))).Should().BeTrue();
        (audio.Prepare(48000, 2)?.Wait(TimeSpan.FromSeconds(30))).Should().BeTrue();
        audio.Prepare(48000, 2).Should().BeNull();

        byte[] firstFrame = [1, 1, 1, 1];
        audio.Queue(new(48000, 2, [2000, 3000]), queueDepth: null);
        opened.Should().Equal((44100, 1), (48000, 2));
        SDL.GetAudioStreamData(playback, firstFrame, firstFrame.Length).Should().Be(firstFrame.Length);
        firstFrame.Should().Equal(0xd0, 0x07, 0xb8, 0x0b);
    }

    /// <summary>
    ///  Stopping the host does not wait for the driver to return.
    /// </summary>
    /// <returns>The asynchronous test.</returns>
    [TestMethod]
    public async Task StopDoesNotWaitForAnOpenInProgress()
    {
        TaskCompletionSource<bool> started = new(TaskCreationOptions.RunContinuationsAsynchronously);
        TaskCompletionSource<bool> release = new(TaskCreationOptions.RunContinuationsAsynchronously);
        MachineHost host = new(new() { ["machine"] = "apple2", ["controllers"] = false }, openAudio: (_, _) =>
        {
            started.TrySetResult(result: true);
            release.Task.WaitAsync(TimeSpan.FromSeconds(60)).GetAwaiter().GetResult();
            return IntPtr.Zero;
        });

        Task? disposing = null;
        try
        {
            host.Start();
            await started.Task.WaitAsync(TimeSpan.FromSeconds(30));
            disposing = Task.Run(host.Dispose);
            await disposing.WaitAsync(TimeSpan.FromSeconds(30));
        }
        finally
        {
            release.TrySetResult(result: true);
            if (disposing is null) { host.Dispose(); }
            else { await disposing.WaitAsync(TimeSpan.FromSeconds(30)); }
        }
    }

    /// <summary>
    ///  The window can take the gate while Start waits, and the PCM from the very first cycles reaches playback.
    /// </summary>
    /// <returns>The asynchronous test.</returns>
    [TestMethod]
    public async Task SlowOpenLeavesTheGateFreeAndPlaysTheFirstBlock()
    {
        TaskCompletionSource<bool> started = new(TaskCreationOptions.RunContinuationsAsynchronously);
        TaskCompletionSource<bool> release = new(TaskCreationOptions.RunContinuationsAsynchronously);
        IntPtr playback = IntPtr.Zero;
        int sampleRate = 0;

        using MachineHost host = new(new() { ["machine"] = "apple2", ["controllers"] = false }, openAudio: Open);
        ulong firstCycle = host.CycleCount;
        ulong lastCycle = firstCycle + 20_000;
        host.HoldAt(lastCycle);
        try
        {
            host.Start();
            await started.Task.WaitAsync(TimeSpan.FromSeconds(30));
            await Task.Run(() => host.WhilePaused(() => host.CycleCount.Should().Be(firstCycle))).WaitAsync(TimeSpan.FromSeconds(30));
        }
        finally
        {
            release.TrySetResult(result: true);
        }

        await Task.Run(host.WaitHeld).WaitAsync(TimeSpan.FromSeconds(30));
        host.CycleCount.Should().Be(lastCycle);
        // The fake has no device; holding before the playback reserve is full lets us inspect all its PCM.
        SDL.GetAudioStreamQueued(playback).Should().Be((int)(20_000L * sampleRate / host.MachineHertz) * sizeof(short));

        IntPtr Open(int rate, int channels)
        {
            started.TrySetResult(result: true);
            release.Task.WaitAsync(TimeSpan.FromSeconds(60)).GetAwaiter().GetResult();
            SDL.AudioSpec spec = new() { Format = SDL.AudioFormat.AudioS16LE, Channels = channels, Freq = rate };
            sampleRate = rate;
            playback = SDL.CreateAudioStream(in spec, in spec);
            return playback;
        }
    }

    /// <summary>
    ///  Once SDL drains its playable audio, its resampler can still have input frames queued.
    /// </summary>
    [TestMethod]
    public void DryResampledStreamCanStillHaveQueuedInput()
    {
        SDL.AudioSpec spec = new() { Format = SDL.AudioFormat.AudioS16LE, Channels = 1, Freq = 48000 };
        IntPtr stream = SDL.CreateAudioStream(in spec, in spec);
        stream.Should().NotBe(IntPtr.Zero);
        try
        {
            SDL.SetAudioStreamFrequencyRatio(stream, 1.005f).Should().BeTrue();
            byte[] samples = new byte[2048];
            SDL.PutAudioStreamData(stream, samples, samples.Length).Should().BeTrue();
            SdlAudio.IsDry(stream).Should().BeFalse();

            SDL.GetAudioStreamData(stream, samples, samples.Length).Should().BeGreaterThan(0);
            SDL.GetAudioStreamQueued(stream).Should().BeGreaterThan(0);
            SdlAudio.IsDry(stream).Should().BeTrue();
        }
        finally
        {
            SDL.DestroyAudioStream(stream);
        }
    }

    /// <summary>
    ///  An SDL pull and the next producer burst are not themselves evidence of clock drift.
    /// </summary>
    [TestMethod]
    public void FeedbackIgnoresVariationsThatAverageToTheTarget()
    {
        long interval = Stopwatch.Frequency / 2;
        AudioQueueFeedback feedback = new();

        feedback.Observe(0, 10).Should().BeNull();
        feedback.Observe(interval / 2, 70).Should().BeNull();
        feedback.Observe(interval, 40).Should().Be(1f);
        feedback.Observe(interval + 1, 40).Should().BeNull();
    }

    /// <summary>
    ///  A sustained queue error changes playback in the right direction without an abrupt pitch shift.
    /// </summary>
    /// <param name="queued">The observed queue depth in milliseconds.</param>
    /// <param name="limit">The limiting playback ratio.</param>
    [TestMethod]
    [DataRow(140.0, 1.005f)]
    [DataRow(10.0, 0.995f)]
    public void PersistentErrorGraduallyChangesPlaybackWithinThePitchLimit(double queued, float limit)
    {
        long interval = Stopwatch.Frequency / 2;
        AudioQueueFeedback feedback = new();
        feedback.Observe(0, queued);

        float first = feedback.Observe(interval, queued) ?? throw new AssertFailedException("Missing first correction.");
        Math.Sign(first - 1).Should().Be(Math.Sign(limit - 1));
        Math.Abs(first - 1).Should().BeLessThan(Math.Abs(limit - 1));
        for (int window = 2; window <= 8; window++)
        {
            float next = feedback.Observe(window * interval, queued) ?? throw new AssertFailedException("Missing correction.");
            Math.Abs(next - 1).Should().BeLessThanOrEqualTo(Math.Abs(limit - 1));
        }

        feedback.Observe(9 * interval, queued).Should().Be(limit);
    }
}
