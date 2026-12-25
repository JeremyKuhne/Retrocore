// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Desktop;
using SDL3;
using System.Diagnostics;

namespace Retrocore.Tests;

/// <summary>
///  Checks playback correction without a physical sound device.
/// </summary>
[TestClass]
public sealed class SdlAudioTests
{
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
