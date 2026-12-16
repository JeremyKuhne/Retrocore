// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines;

/// <summary>
///  A machine's memory as a debugger looks at and changes it: what backs each address now, and writing RAM without
///  touching a device.
/// </summary>
/// <remarks>
///  <para>
///   <see cref="IMachine.Peek"/> reads it. Addresses are as wide as any CPU's; a machine whose address bus is
///   narrower uses only the bits its CPU drives, as <see cref="IMachine.Peek"/> does.
///  </para>
/// </remarks>
public interface IMemoryInspection
{
    /// <summary>
    ///  Gets the area the CPU reads at an address now, a value of the machine's own memory-area enumeration.
    /// </summary>
    /// <param name="address">The CPU address.</param>
    /// <returns>The area.</returns>
    Enum ReadArea(uint address);

    /// <summary>
    ///  Gets the area the CPU writes at an address now, which can differ from <see cref="ReadArea"/>, as the IIe's
    ///  auxiliary RAM does with RAMWRT on.
    /// </summary>
    /// <param name="address">The CPU address.</param>
    /// <returns>The area.</returns>
    Enum WriteArea(uint address);

    /// <summary>
    ///  Gets what kind of memory the CPU reads at an address now, as <see cref="MemoryMap"/> records it.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   It is <see cref="KindOf"/> the area there, except where an area has holes, as the Kaypro's ROM window does
    ///   past its 2K monitor, which read nothing.
    ///  </para>
    /// </remarks>
    /// <param name="address">The CPU address.</param>
    /// <returns>The kind.</returns>
    MemoryKind KindAt(uint address);

    /// <summary>
    ///  Gets what kind of memory an area of <see cref="ReadArea"/> is, wherever it is mapped.
    /// </summary>
    /// <param name="area">The area, a value of the machine's own memory-area enumeration.</param>
    /// <returns>The kind, or <see cref="MemoryKind.None"/> for a value of another enumeration.</returns>
    MemoryKind KindOf(Enum area);

    /// <summary>
    ///  Gets whether an area is the video's own memory, apart from the RAM programs run in, such as the PET's screen
    ///  or the VIC-20's colour RAM. Its kind can be <see cref="MemoryKind.Io"/>, where it keeps fewer bits than are
    ///  stored, yet <see cref="Poke"/> writes it.
    /// </summary>
    /// <param name="area">The area.</param>
    /// <returns>Whether it is video memory.</returns>
    bool IsVideo(Enum area);

    /// <summary>
    ///  Gets whether <see cref="Poke"/> can write an address now: whether the CPU reads RAM there, or the video's
    ///  own memory, rather than ROM, a device or nothing.
    /// </summary>
    /// <param name="address">The CPU address.</param>
    /// <returns>Whether a write would succeed.</returns>
    bool CanPoke(uint address);

    /// <summary>
    ///  Writes the memory the CPU reads at an address, for a debugger: no device sees the write, and no soft switch,
    ///  latch or interrupt flag changes.
    /// </summary>
    /// <param name="address">The CPU address.</param>
    /// <param name="value">The byte.</param>
    /// <exception cref="ArgumentException"><see cref="CanPoke"/> is false for the address.</exception>
    void Poke(uint address, byte value);
}
