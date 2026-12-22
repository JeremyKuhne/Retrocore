// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Apple2;

/// <summary>
///  What a card uses of the machine whose slot it is in.
/// </summary>
internal interface IApple2SlotHost
{
    /// <summary>
    ///  Gets the machine's cycles since power-up, of the slots' 1.02 MHz clock.
    /// </summary>
    ulong CycleCount { get; }

    /// <summary>
    ///  Reads the machine's memory as its processor sees it, changing nothing.
    /// </summary>
    /// <param name="address">The address, in bank <c>$00</c> of an Apple IIgs.</param>
    /// <returns>The byte.</returns>
    byte Peek(ushort address);

    /// <summary>
    ///  Writes the machine's memory as its processor sees it.
    /// </summary>
    /// <param name="address">The address, in bank <c>$00</c> of an Apple IIgs.</param>
    /// <param name="value">The byte.</param>
    void Write(ushort address, byte value);
}
