// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Osi;

/// <summary>
///  What the 6502 and 6800 builds of the Model 400 share beyond the bus.
/// </summary>
internal static class Osi400Machines
{
    /// <summary>
    ///  Gets what kind of memory an area is.
    /// </summary>
    /// <param name="area">The area.</param>
    /// <returns>Its kind.</returns>
    public static MemoryKind Kind(Osi400MemoryArea area) => area switch
    {
        Osi400MemoryArea.Ram => MemoryKind.Ram,
        Osi400MemoryArea.Acia or Osi400MemoryArea.Pia => MemoryKind.Io,
        Osi400MemoryArea.Prom or Osi400MemoryArea.SecondProm => MemoryKind.Rom,
        _ => MemoryKind.None
    };

    /// <summary>
    ///  Types an ASCII key on the terminal.
    /// </summary>
    /// <param name="bus">The board.</param>
    /// <param name="code">The key's code.</param>
    /// <returns>Whether the terminal has the key.</returns>
    public static bool Type(Osi400Bus bus, int code)
    {
        if (code is < 0 or > 0x7F) { return false; }
        bus.Terminal.Type((byte)code);
        return true;
    }

    /// <summary>
    ///  Gets the keys typed that a program hasn't read: those the terminal hasn't sent, and one in the ACIA.
    /// </summary>
    /// <param name="bus">The board.</param>
    /// <returns>The count.</returns>
    public static int Pending(Osi400Bus bus) =>
        bus.Terminal.PendingKeys + ((bus.Acia.Status & Acia6850.ReceiveFull) != 0 ? 1 : 0);

    /// <summary>
    ///  Writes a byte of RAM.
    /// </summary>
    /// <param name="bus">The board.</param>
    /// <param name="address">The address.</param>
    /// <param name="value">The byte.</param>
    /// <exception cref="ArgumentException">The address is not RAM.</exception>
    public static void Poke(Osi400Bus bus, ushort address, byte value)
    {
        if (bus.Area(address) != Osi400MemoryArea.Ram) { throw new ArgumentException($"${address:X4} is not RAM."); }
        bus.Write(address, value);
    }
}
