// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Ti99;

/// <summary>
///  The memory a cartridge has at <c>&gt;6000</c>-<c>&gt;7FFF</c>, which the cartridge (GROM) port selects with ROMG;
///  a cartridge's GROMs are on the port's GROM lines and are the bus's <see cref="Ti99Bus.Groms"/>.
/// </summary>
/// <remarks>
///  <para>
///   The space is on the 8-bit side, so a word is two byte cycles, the odd byte's first. A write reaches the cartridge
///   too, which is how Extended BASIC pages its upper 4 KB (TI-99/4A Console and Peripheral Expansion System Technical
///   Data, B.1.6.1).
///  </para>
/// </remarks>
public interface ITi99CartridgeRom
{
    /// <summary>
    ///  Reads one byte cycle.
    /// </summary>
    /// <param name="address">The byte's address, <c>&gt;6000</c>-<c>&gt;7FFF</c>.</param>
    /// <returns>The byte driven onto D0-D7, or <see langword="null"/> when nothing drives it.</returns>
    byte? Read(ushort address);

    /// <summary>
    ///  Reads a byte without a bus cycle, for the debugger: what <see cref="Read"/> would give now, with no effect.
    /// </summary>
    /// <param name="address">The byte's address, <c>&gt;6000</c>-<c>&gt;7FFF</c>.</param>
    /// <returns>
    ///  The byte, or <see langword="null"/> when nothing would drive it or it can't be read without effects.
    /// </returns>
    byte? Peek(ushort address);

    /// <summary>
    ///  Writes one byte cycle.
    /// </summary>
    /// <param name="address">The byte's address, <c>&gt;6000</c>-<c>&gt;7FFF</c>.</param>
    /// <param name="value">The byte on D0-D7.</param>
    void Write(ushort address, byte value);

    /// <summary>
    ///  Writes one CRU bit, which the port carries on CRUCLK, A3-A14 and CRUOUT; most cartridges ignore it. None
    ///  drives CRUIN, so a read there gives what the rest of the console does.
    /// </summary>
    /// <param name="bitAddress">The bit's address on A3-A14, half of software's CRU address.</param>
    /// <param name="value">The bit on CRUOUT.</param>
    void WriteCru(ushort bitAddress, bool value);
}
