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
///   controller's), which is how it works in a Multi-Pak's slot beside the disk controller; here it sits beside the
///   disk controller and a ROM pack as if in one. Its 4 KB ROM, the terminal program, is not fitted: the ROM space
///   stays the disk controller's or the ROM pack's.
///  </para>
///  <para>
///   The ACIA's interrupt drives CART high, as MAME's <c>coco_rs232</c> has it: PIA 1's CB1 sees it rise (an FIRQ when
///   its interrupt is enabled, on the rising edge Color BASIC sets), and on a CoCo 3 so does the GIME's cartridge
///   interrupt. It is clocked beside a ROM pack too, though a pack that starts itself drives CART with Q. What the
///   ACIA sends goes to <see cref="Device"/>, whose file the host names with Record, and to
///   <see cref="Transmitted"/>; the other end of the line delivers characters with <see cref="Receive"/>. The RESET
///   button resets the ACIA: its command and control registers clear, and a character it was sending or had
///   received and not yet given up is dropped. With nothing connected, the modem inputs are held active: carrier,
///   data set ready and clear to send.
///  </para>
/// </remarks>
public sealed class CocoRs232Pak : ISerialLine
{
    /// <summary>
    ///  The address of the first of the ACIA's four registers.
    /// </summary>
    public const ushort Base = 0xFF68;

    /// <summary>
    ///  Creates the pak.
    /// </summary>
    public CocoRs232Pak() => Acia.Transmitted = Send;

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

    private void Send(byte value)
    {
        Device.Send(value);
        Transmitted?.Invoke(value);
    }
}
