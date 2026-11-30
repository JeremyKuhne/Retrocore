// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines;

/// <summary>
///  A clock's rate as an exact ratio, ticks per second: <paramref name="Numerator"/> ticks every
///  <paramref name="Denominator"/> seconds, as the Apple III's slot clock runs 11,250,000 ticks every 11 seconds.
/// </summary>
/// <param name="Numerator">The ticks.</param>
/// <param name="Denominator">The seconds they take, at least one.</param>
public readonly record struct ClockRate(ulong Numerator, ulong Denominator)
{
    /// <summary>
    ///  Gets a whole number of ticks a second.
    /// </summary>
    /// <param name="hertz">The ticks a second.</param>
    /// <returns>The rate.</returns>
    public static ClockRate FromHertz(int hertz) => new((ulong)hertz, 1);

    /// <summary>
    ///  Gets the ticks a second, rounded to a <see langword="double"/>.
    /// </summary>
    public double Hertz => (double)Numerator / Denominator;
}
