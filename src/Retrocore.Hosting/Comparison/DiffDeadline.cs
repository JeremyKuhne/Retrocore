// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Diagnostics;

namespace Retrocore.Hosting.Comparison;

/// <summary>
///  When to stop looking for a better comparison.
/// </summary>
/// <param name="limit">How long to look, or <see cref="Timeout.InfiniteTimeSpan"/>.</param>
internal sealed class DiffDeadline(TimeSpan limit)
{
    private readonly long _start = Stopwatch.GetTimestamp();

    /// <summary>
    ///  Gets whether <see cref="HasPassed"/> stopped anything.
    /// </summary>
    internal bool WasMissed { get; private set; }

    /// <summary>
    ///  Finds whether it is time to stop, which it stays from then on.
    /// </summary>
    /// <returns>Whether it is.</returns>
    internal bool HasPassed()
    {
        WasMissed |= limit != Timeout.InfiniteTimeSpan && Stopwatch.GetElapsedTime(_start) >= limit;
        return WasMissed;
    }
}
