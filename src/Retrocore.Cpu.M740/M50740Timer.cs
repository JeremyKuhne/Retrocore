// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M740;

/// <summary>
///  One of the M50740's counters, a prescaler or a timer, with the latch it reloads from.
/// </summary>
internal struct M50740Timer
{
    private bool _reload;

    /// <summary>
    ///  Gets the count, which its register reads.
    /// </summary>
    public byte Count { get; private set; }

    /// <summary>
    ///  Gets the latch.
    /// </summary>
    public byte Latch { get; private set; }

    /// <summary>
    ///  Loads the latch and the count, as a write of the register does.
    /// </summary>
    /// <param name="value">The value.</param>
    public void Load(byte value)
    {
        Latch = value;
        Count = value;
        _reload = false;
    }

    /// <summary>
    ///  Counts as a prescaler, whose ratio is the latch plus 2.
    /// </summary>
    /// <returns><see langword="true"/> on the count that reloads it, which clocks its timers.</returns>
    public bool CountPrescaler()
    {
        if (_reload)
        {
            _reload = false;
            Count = Latch;
            return true;
        }

        if (Count == 0)
        {
            _reload = true;
        }
        else
        {
            Count--;
        }

        return false;
    }

    /// <summary>
    ///  Counts as a timer, which reloads on the count after its 0.
    /// </summary>
    /// <returns><see langword="true"/> as it reaches 0 or, with a latch of 0, stays there: its interrupt.</returns>
    public bool CountTimer()
    {
        if (Count == 0)
        {
            Count = Latch;
            return Latch == 0;
        }

        return --Count == 0;
    }
}
