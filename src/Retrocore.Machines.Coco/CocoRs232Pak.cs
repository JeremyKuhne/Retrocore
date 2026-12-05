// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Coco;

/// <summary>
///  Radio Shack's Deluxe RS-232 Program Pak (26-2226): a 6551 ACIA, with a 1.8432 MHz crystal, at
///  <c>$FF68-$FF6B</c>, whose interrupt drives the cartridge port's CART line.
/// </summary>
/// <remarks>
///  <para>
///   The pak decodes its own addresses rather than using the port's SCS select (<c>$FF40-$FF5F</c>, the disk
///   controller's), which is how it works in a Multi-Pak's slot beside the disk controller (<see cref="CocoMultiPak"/>):
///   its ACIA answers from any slot. Its 4 KB ROM, the terminal program, is given to the constructor: the debug host
///   fits its dump (<see cref="RomFileName"/>, MAME's name) or builds it from the SDK's <c>Rs232Pak.asm</c>. The ROM
///   answers the port's CTS select and takes twelve address lines, so it repeats across <c>$C000-$FEFF</c>; in a
///   Multi-Pak it is there while the pak's slot is the CTS slot. The pak does not start itself; as its manual says,
///   <c>EXEC &amp;HC000</c> brings up its Protocol Menu.
///  </para>
///  <para>
///   CART is the ACIA's IRQ, active low, with the pak's pull-up, as its schematic has it: high while the pak is fitted,
///   and low while the ACIA interrupts. PIA 1's CB1 sees the fall on the falling edge the terminal ROM sets, an FIRQ as
///   the interrupt starts, and on a CoCo 3 the GIME's cartridge interrupt is raised. MAME's <c>coco_rs232</c> drives
///   CART high instead. In a Multi-Pak its CART reaches PIA 1 only while its slot is the CTS slot.
///   What the ACIA sends goes to <see cref="Device"/>, whose file the host names with Record, and to
///   <see cref="Transmitted"/>; the other end of the line delivers characters with <see cref="Receive"/>, as
///   <see cref="Sender"/> does with the host's, which the RESET button does not reach. The RESET button resets the
///   ACIA: its command and control registers clear, and a character it was sending or had received unread is
///   dropped. With nothing connected, the modem inputs are held active: carrier, data set ready
///   and clear to send.
///  </para>
/// </remarks>
public sealed class CocoRs232Pak : CocoPak, ISerialLine
{
    /// <summary>
    ///  The address of the first of the ACIA's four registers.
    /// </summary>
    public const ushort Base = 0xFF68;

    /// <summary>
    ///  The size of the pak's ROM.
    /// </summary>
    public const int RomSize = 0x1000;

    /// <summary>
    ///  MAME's file name for the dump of the pak's ROM, in its <c>coco_rs232</c> set.
    /// </summary>
    public const string RomFileName = "deluxe_rs-232_program_pak_1983_26-2226_tandy.rom";

    /// <summary>
    ///  Creates the pak, with its terminal ROM or without it.
    /// </summary>
    /// <param name="rom">The 4 KB ROM, or empty for none.</param>
    /// <exception cref="ArgumentException">The ROM is not 4 KB.</exception>
    public CocoRs232Pak(ReadOnlySpan<byte> rom = default)
    {
        if (!rom.IsEmpty)
        {
            if (rom.Length != RomSize)
            {
                throw new ArgumentException(
                    $"The RS-232 Pak's ROM ({RomFileName}) is 4 KB, not {rom.Length} bytes.",
                    nameof(rom));
            }

            Rom = new(rom, autostart: false);
        }

        Acia.Transmitted = Send;
        Sender = new(this, CocoTiming.UnitsPerSlowCycle);
        Device.Input = Sender;
    }

    /// <summary>
    ///  Gets the pak's terminal ROM, which does not start itself, or null when it is not fitted.
    /// </summary>
    public CocoCartridge? Rom { get; }

    /// <summary>
    ///  Gets the ACIA, which the machine clocks in its time units.
    /// </summary>
    public Acia6551 Acia { get; } = new(CocoTiming.TimeRate);

    /// <summary>
    ///  Gets the pak's output, which the host sends to a file.
    /// </summary>
    public OutputDevice Device { get; } = OutputDevice.SerialPort(
        "rs232",
        "RS-232 Pak",
        "Deluxe RS-232 Program Pak (26-2226)",
        "6551 ACIA at $FF68");

    /// <summary>
    ///  Gets the far end of the line, which sends the host's characters to the ACIA at its rate, each once the last has
    ///  been read, as a line with flow control would.
    /// </summary>
    public SerialSender Sender { get; }

    /// <inheritdoc/>
    public Action<byte>? Transmitted { get; set; }

    /// <summary>
    ///  Gets the CPU cycles, at the slow rate, one character takes at the ACIA's programmed rate and format.
    /// </summary>
    public int CyclesPerCharacter =>
        (Acia.CyclesPerCharacter + CocoTiming.UnitsPerSlowCycle - 1) / CocoTiming.UnitsPerSlowCycle;

    /// <inheritdoc/>
    public bool CanReceive => Acia.CanReceive;

    /// <inheritdoc/>
    public void Receive(byte value) => Acia.Receive(value);

    /// <summary>
    ///  Gets whether an address is one of the pak's registers.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>Whether it is.</returns>
    internal static bool Decodes(ushort address) => (address & 0xFFFC) == Base;

    /// <inheritdoc/>
    internal override CocoCartridge? CtsRom => Rom;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   CART is the ACIA's IRQ, active low, over the pak's pull-up.
    ///  </para>
    /// </remarks>
    internal override bool? Cart(bool q) => !Acia.Interrupt;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The pak decodes <c>$FF68-$FF6B</c> itself, whatever SCS does.
    ///  </para>
    /// </remarks>
    internal override byte? Read(ushort address, bool scs, byte floating) =>
        Decodes(address) ? Acia.Read(address) : null;

    /// <inheritdoc/>
    internal override byte? Peek(ushort address, bool scs, byte floating) =>
        Decodes(address) ? Acia.Peek(address) : null;

    /// <inheritdoc/>
    internal override void Write(ushort address, byte value, bool scs)
    {
        if (Decodes(address)) { Acia.Write(address, value); }
    }

    /// <summary>
    ///  Advances the ACIA and the far end of its line.
    /// </summary>
    /// <param name="units">The cycle's time units.</param>
    internal override void Tick(int units)
    {
        Sender.Advance(units);
        Acia.Advance(units);
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   RESET clears the ACIA: its command and control registers, and a character it was sending or had received
    ///   unread. The far end of the line keeps what waits there.
    ///  </para>
    /// </remarks>
    internal override void Reset() => Acia.Reset();

    private void Send(byte value)
    {
        Device.Send(value);
        Transmitted?.Invoke(value);
    }
}
