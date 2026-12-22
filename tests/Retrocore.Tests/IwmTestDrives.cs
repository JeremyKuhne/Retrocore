// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  Drives for an IWM's tests, which give their transitions at the times they are told and keep those written.
/// </summary>
internal sealed class IwmTestDrives : IIwmDrives
{
    private int _now;

    /// <inheritdoc/>
    public bool Sense { get; set; }

    /// <summary>
    ///  Gets the phases and enabled drives set.
    /// </summary>
    public List<(int Phases, int Drive)> Lines { get; } = [];

    /// <summary>
    ///  Gets the times of the transitions to read, in clocks turned.
    /// </summary>
    public List<int> Pulses { get; } = [];

    /// <summary>
    ///  Gets the times of the transitions written, in clocks turned.
    /// </summary>
    public List<int> Written { get; } = [];

    /// <summary>
    ///  Gets the clocks the write request was on for.
    /// </summary>
    public int WritingClocks { get; private set; }

    /// <summary>
    ///  Gets the clocks that passed with no drive enabled.
    /// </summary>
    public ulong Waited { get; private set; }

    /// <inheritdoc/>
    public void Wait(ulong clocks) => Waited += clocks;

    /// <inheritdoc/>
    public void SetLines(int phases, int drive) => Lines.Add((phases, drive));

    /// <inheritdoc/>
    public int Read(int clocks, out bool pulse)
    {
        int start = _now;
        int next = Pulses.Where(time => time > start).DefaultIfEmpty(int.MaxValue).Min();
        pulse = next <= start + clocks;
        _now = pulse ? next : start + clocks;
        return _now - start;
    }

    /// <inheritdoc/>
    public void Write(int clocks, bool transition)
    {
        _now += clocks;
        WritingClocks += clocks;
        if (transition) { Written.Add(_now); }
    }
}
