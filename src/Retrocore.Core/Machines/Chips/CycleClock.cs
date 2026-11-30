// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  A count of the clock cycles a machine has run, which chips that keep time lazily read to catch up to.
/// </summary>
/// <remarks>
///  <para>
///   A machine advances it where it would have ticked those chips, once a cycle; the chips then do a cycle's work
///   only when something reads or changes them, or when an event of theirs is due.
///  </para>
/// </remarks>
public sealed class CycleClock
{
    /// <summary>
    ///  Gets the cycles run.
    /// </summary>
    public long Cycles { get; private set; }

    /// <summary>
    ///  Counts a cycle.
    /// </summary>
    public void Advance() => Cycles++;
}
