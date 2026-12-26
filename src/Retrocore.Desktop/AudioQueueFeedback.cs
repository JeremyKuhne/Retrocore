// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Diagnostics;

namespace Retrocore.Desktop;

/// <summary>
///  Holds the SDL input queue near its target by adjusting playback, without touching the machine's clock.
/// </summary>
internal struct AudioQueueFeedback
{
    /// <summary>
    ///  Gets the target duration of queued PCM in milliseconds.
    /// </summary>
    internal const double TargetMilliseconds = 40;

    private const float MaximumCorrection = 0.005f;
    private const float MaximumStep = 0.001f;
    private const double Gain = 0.0005;
    private static readonly long s_interval = Stopwatch.Frequency / 2;

    private long _nextUpdate;
    private double _sum;
    private int _count;
    private float _correction;

    /// <summary>
    ///  Averages the depth across several device reads before nudging their rate.
    /// </summary>
    /// <param name="timestamp">The observation time in <see cref="Stopwatch"/> ticks.</param>
    /// <param name="queuedMilliseconds">The input queue duration before the next PCM block.</param>
    /// <returns>The new playback ratio at the end of the interval, or null before it ends.</returns>
    internal float? Observe(long timestamp, double queuedMilliseconds)
    {
        if (_nextUpdate == 0) { _nextUpdate = timestamp + s_interval; }
        _sum += queuedMilliseconds;
        _count++;
        if (timestamp < _nextUpdate) { return null; }

        double error = _sum / _count - TargetMilliseconds;
        float desired = (float)Math.Clamp(error * Gain, -MaximumCorrection, MaximumCorrection);
        _correction += Math.Clamp(desired - _correction, -MaximumStep, MaximumStep);
        _nextUpdate = timestamp + s_interval;
        _sum = 0;
        _count = 0;
        return 1 + _correction;
    }
}
