// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Coco;

/// <summary>
///  What fits the cartridge port, or a slot of a Multi-Pak: a ROM pack, the disk controller, the RS-232 Pak or the
///  Multi-Pak itself.
/// </summary>
/// <remarks>
///  <para>
///   Tandy called them Program Paks. The port gives a pak the whole address and data bus, the CTS select for its ROM
///   at <c>$C000-$FEFF</c>, the SCS select for <c>$FF40-$FF5F</c>, RESET, E and Q; a pak drives CART, which reaches
///   PIA 1's CB1, and may drive NMI and HALT. A pak that decodes its own addresses, as the RS-232 Pak does
///   <c>$FF68-$FF6B</c>, answers without SCS.
///  </para>
/// </remarks>
public abstract class CocoPak
{
    /// <summary>
    ///  Creates the pak; only this assembly's paks fit, as the bus relies on what each drives.
    /// </summary>
    private protected CocoPak()
    {
    }

    /// <summary>
    ///  Gets the ROM CTS selects, or null when the pak has none there.
    /// </summary>
    internal abstract CocoCartridge? CtsRom { get; }

    /// <summary>
    ///  Gets whether the pak drives NMI.
    /// </summary>
    internal virtual bool DrivesNonMaskableInterrupt => false;

    /// <summary>
    ///  Gets whether the pak drives HALT.
    /// </summary>
    internal virtual bool DrivesHalt => false;

    /// <summary>
    ///  Gets the level the pak drives CART to, or null when it leaves CART alone.
    /// </summary>
    /// <param name="q">The Q clock's level this cycle.</param>
    /// <returns>The level, true high.</returns>
    internal virtual bool? Cart(bool q) => null;

    /// <summary>
    ///  Reads an I/O address the cartridge port passes on, <c>$FF40-$FF9F</c>.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="scs">Whether SCS selects the pak: <c>$FF40-$FF5F</c>, and in a Multi-Pak the SCS slot.</param>
    /// <param name="floating">The floating bus's value.</param>
    /// <returns>What the pak drives, or null when it does not decode the address.</returns>
    internal virtual byte? Read(ushort address, bool scs, byte floating) => null;

    /// <summary>
    ///  Reads as <see cref="Read"/> does, without side effects.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="scs">Whether SCS selects the pak.</param>
    /// <param name="floating">The floating bus's value.</param>
    /// <returns>What the pak would drive, or null when it does not decode the address.</returns>
    internal virtual byte? Peek(ushort address, bool scs, byte floating) => null;

    /// <summary>
    ///  Writes an I/O address the cartridge port passes on, <c>$FF40-$FF9F</c>.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="value">The value.</param>
    /// <param name="scs">Whether SCS selects the pak.</param>
    internal virtual void Write(ushort address, byte value, bool scs)
    {
    }

    /// <summary>
    ///  Advances the pak by a cycle's time units.
    /// </summary>
    /// <param name="units">The time units.</param>
    internal virtual void Tick(int units)
    {
    }

    /// <summary>
    ///  Takes the RESET line, as the RESET button and power-on do.
    /// </summary>
    internal virtual void Reset()
    {
    }
}
