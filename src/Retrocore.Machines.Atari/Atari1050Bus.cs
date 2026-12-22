// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;

namespace Retrocore.Machines.Atari;

/// <summary>
///  The 1050's memory map, as its 6507 sees it through 13 address lines (1050 Disk Drive Field Service Manual,
///  schematics, pages 5-3 and 5-4).
/// </summary>
/// <remarks>
///  <para>
///   A12 selects the 4 KB ROM, <c>$1000-$1FFF</c>, which the firmware runs at <c>$F000-$FFFF</c>. Below it, A10 selects
///   the WD2793 (<c>$0400-$0403</c>). With A10 clear, A7 selects the 6532: its RAM with A9 clear (<c>$0080-$00FF</c>)
///   and its registers with A9 set (<c>$0280-$029F</c>). With A7 clear, the 6810's 128 bytes answer with A9 clear
///   (<c>$0000-$007F</c>), and nothing with A9 set. A8 isn't decoded, so page 1, with the stack, is page 0 again; nor
///   is A11.
///  </para>
///  <para>
///   The WD2793's data bus is true, where the 810's FD1771 has an inverted one. The disks hold the 810's inverted
///   bytes all the same: this firmware inverts each one itself.
///  </para>
/// </remarks>
public sealed class Atari1050Bus : IBus<ushort, byte>
{
    private readonly Atari1050 _drive;

    /// <summary>
    ///  Builds the drive's memory map.
    /// </summary>
    /// <param name="drive">The drive whose chips it reaches.</param>
    internal Atari1050Bus(Atari1050 drive) => _drive = drive;

    /// <inheritdoc/>
    public byte Read(ushort address) => Access(address, write: false, value: 0, peek: false);

    /// <inheritdoc/>
    public void Write(ushort address, byte value) => Access(address, write: true, value, peek: false);

    /// <summary>
    ///  Reads without side effects, for the debugger.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The byte.</returns>
    public byte Peek(ushort address) => Access(address, write: false, value: 0, peek: true);

    /// <summary>
    ///  Gets what answers at an address, for the debugger.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns><c>ram</c>, <c>rom</c>, <c>io</c> or <c>none</c>.</returns>
    internal static string KindAt(ushort address)
    {
        if ((address & 0x1000) != 0) { return "rom"; }
        if ((address & 0x0400) != 0 || (address & 0x0280) == 0x0280) { return "io"; }
        return (address & 0x0200) != 0 ? "none" : "ram";
    }

    private byte Access(ushort address, bool write, byte value, bool peek)
    {
        if ((address & 0x1000) != 0) { return _drive.Rom[address & 0x0FFF]; }

        if ((address & 0x0400) != 0)
        {
            int register = address & 3;
            if (write)
            {
                _drive.ChipWritten();
                _drive.BusFdc.Write(register, value);
                return value;
            }

            return peek ? _drive.BusFdc.Peek(register) : _drive.BusFdc.Read(register);
        }

        if ((address & 0x0200) == 0)
        {
            Span<byte> ram = (address & 0x0080) != 0 ? _drive.BusRiot.Ram : _drive.BusRam;
            if (write) { ram[address & 0x7F] = value; }
            return ram[address & 0x7F];
        }

        // Nothing answers; the bus floats.
        if ((address & 0x0080) == 0) { return 0xFF; }

        // A look leaves the 6532 as the firmware last saw it.
        if (!peek) { _drive.UpdateInputs(); }
        if (write)
        {
            _drive.ChipWritten();
            _drive.BusRiot.Write(address & 0x1F, value);
            _drive.UpdateOutputs();
            return value;
        }

        return peek ? _drive.BusRiot.Peek(address & 0x1F) : _drive.BusRiot.Read(address & 0x1F);
    }
}
