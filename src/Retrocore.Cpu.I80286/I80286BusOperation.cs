// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I80286;

/// <summary>
///  A bus cycle the bus unit has been asked for, has chosen, or is running.
/// </summary>
internal struct I80286BusOperation
{
    /// <summary>
    ///  What it is for, or <see cref="I80286BusCycle.None"/> when there is none.
    /// </summary>
    public I80286BusCycle Cycle;

    /// <summary>
    ///  The physical address, or the port.
    /// </summary>
    public uint Address;

    /// <summary>
    ///  The data to write.
    /// </summary>
    public ushort Value;

    /// <summary>
    ///  Whether it moves a word in this cycle.
    /// </summary>
    public bool IsWord;

    /// <summary>
    ///  Whether this is the first byte of a word at an odd address.
    /// </summary>
    public bool IsLowHalf;

    /// <summary>
    ///  Whether this is the second byte of a word at an odd address.
    /// </summary>
    public bool IsHighHalf;

    /// <summary>
    ///  Whether it is locked to the cycle after it.
    /// </summary>
    public bool IsLocked;

    /// <summary>
    ///  Whether the second byte of a word at an odd address, which follows this one, is locked to the cycle after it.
    /// </summary>
    public bool IsHighHalfLocked;

    /// <summary>
    ///  Whether a write's data is what the read before it gives.
    /// </summary>
    public bool WritesLatch;

    /// <summary>
    ///  Whether a fetch's bytes are no longer wanted, because the program went elsewhere.
    /// </summary>
    public bool IsStale;

    /// <summary>
    ///  Where a read's data goes in the step log, or <see cref="NoStep"/>.
    /// </summary>
    public byte Step;

    /// <summary>
    ///  The <see cref="Step"/> of a cycle whose data isn't logged.
    /// </summary>
    public const byte NoStep = byte.MaxValue;
}
