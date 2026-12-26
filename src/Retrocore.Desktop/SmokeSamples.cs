// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Desktop;

/// <summary>
///  A fixed-size ring of measurements. The count and any recorded extrema cover the whole interval.
/// </summary>
/// <param name="capacity">How many of the latest samples to keep.</param>
internal sealed class SmokeSamples(int capacity = 16384)
{
    private readonly double[] _values = new double[capacity];

    /// <summary>
    ///  Gets the number of samples recorded.
    /// </summary>
    internal int Count { get; private set; }

    /// <summary>
    ///  Gets the smallest sample.
    /// </summary>
    internal double Minimum { get; private set; } = double.PositiveInfinity;

    /// <summary>
    ///  Gets the largest sample.
    /// </summary>
    internal double Maximum { get; private set; }

    /// <summary>
    ///  Records a sample and updates the extrema.
    /// </summary>
    /// <param name="value">The measurement in milliseconds.</param>
    internal void Add(double value)
    {
        Append(value);
        Minimum = Math.Min(Minimum, value);
        Maximum = Math.Max(Maximum, value);
    }

    /// <summary>
    ///  Records a sample without tracking extrema.
    /// </summary>
    /// <param name="value">The measurement in milliseconds.</param>
    internal void Append(double value)
    {
        _values[Count % _values.Length] = value;
        Count++;
    }

    /// <summary>
    ///  Starts a new measurement interval.
    /// </summary>
    internal void Restart()
    {
        Count = 0;
        Minimum = double.PositiveInfinity;
        Maximum = 0;
    }

    /// <summary>
    ///  Copies and sorts the most recent samples.
    /// </summary>
    /// <returns>The samples in ascending order.</returns>
    internal double[] Sorted()
    {
        double[] sorted = _values[..Math.Min(Count, _values.Length)];
        Array.Sort(sorted);
        return sorted;
    }

    /// <summary>
    ///  Finds the nearest-rank percentile of the sorted samples.
    /// </summary>
    /// <param name="sorted">Samples in ascending order.</param>
    /// <param name="percent">The percentile, 0 to 100.</param>
    /// <returns>The sample at that rank, or 0 if there are no samples.</returns>
    internal static double Percentile(ReadOnlySpan<double> sorted, double percent) => sorted.IsEmpty
        ? 0
        : sorted[Math.Clamp((int)Math.Ceiling(percent / 100 * sorted.Length) - 1, 0, sorted.Length - 1)];
}
