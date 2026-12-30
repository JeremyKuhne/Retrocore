// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Commodore.Serial;

/// <summary>
///  The 1571's memory map, which its 20-pin gate array (64H157) decodes from A10 and A12-A15.
/// </summary>
/// <remarks>
///  <para>
///   The service manual's address decode map: RAM at <c>$0000-$07FF</c>, VIA 1 at <c>$1800-$1BFF</c>, VIA 2 at
///   <c>$1C00-$1FFF</c>, the WD1770 (CS1) at <c>$2000-$3FFF</c> and the CIA (CS2) at <c>$4000-$7FFF</c>. The manual
///   gives ROME as <c>$C000-$FFFF</c>, which disagrees with its own 32K ROM; <em>1571 Internals</em> (5.2.1) puts
///   the ROM at <c>$8000-$FFFF</c>. A11 is not decoded, so the 2K of RAM answers again at <c>$0800</c> and the VIAs at
///   <c>$1000</c> and <c>$1400</c> (inferred from the decoded lines); within its range each chip repeats its
///   registers.
///  </para>
/// </remarks>
public sealed class Cbm1571Bus : IBus<ushort, byte>
{
    private readonly Cbm1571 _drive;

    /// <summary>
    ///  Builds the drive's memory map.
    /// </summary>
    /// <param name="drive">The drive whose chips it reaches.</param>
    internal Cbm1571Bus(Cbm1571 drive) => _drive = drive;

    /// <inheritdoc/>
    public byte Read(ushort address) => Access(address, write: false, value: 0, peek: false);

    /// <inheritdoc/>
    public void Write(ushort address, byte value) => Access(address, write: true, value, peek: false);

    /// <summary>
    ///  Reads without side effects, for the debugger: a VIA or the CIA shows its inputs as the last cycle left them.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The byte.</returns>
    public byte Peek(ushort address) => Access(address, write: false, value: 0, peek: true);

    private byte Access(ushort address, bool write, byte value, bool peek)
    {
        if (address >= 0x8000) { return _drive.Rom[address & 0x7FFF]; }

        if (address >= 0x4000)
        {
            byte register = (byte)(address & 0x0F);
            if (!peek) { _drive.WatchChipAccess(isPortB: false, write, value); }
            if (write)
            {
                _drive.BusCia.Write(register, value);
                _drive.UpdateOutputs();
                return value;
            }

            return peek ? _drive.BusCia.Peek(register) : _drive.BusCia.Read(register);
        }

        if (address >= 0x2000)
        {
            int controllerRegister = address & 3;
            if (!peek) { _drive.WatchChipAccess(isPortB: false, write, value); }
            if (write)
            {
                _drive.BusController.Write(controllerRegister, value);
                return value;
            }

            return peek ? _drive.BusController.Peek(controllerRegister) : _drive.BusController.Read(controllerRegister);
        }

        if (address < 0x1000)
        {
            int a = address & 0x07FF;
            if (write) { _drive.BusRam[a] = value; }
            return _drive.BusRam[a];
        }

        bool isDiskVia = (address & 0x0400) != 0;
        Via6522 via = isDiskVia ? _drive.BusVia2 : _drive.BusVia1;

        // An access to VIA 2 lets BYTE go in the 1571 mode (the 40-pin gate array's TED; inferred from DOS 3.0, whose
        // 2 MHz byte loops reach $1C00 after each byte they wait for).
        if (!peek && isDiskVia) { _drive.ReleaseByte(); }
        byte viaRegister = (byte)(address & 0x0F);
        // Bringing the inputs up to date can set VIA 1's ATN flag and pull the bus, so a peek leaves them.
        if (!peek)
        {
            _drive.UpdateInputs();
            _drive.WatchChipAccess(isPortB: isDiskVia && viaRegister == 0, write, value);
        }

        if (write)
        {
            via.Write(viaRegister, value);
            _drive.UpdateOutputs();
            return value;
        }

        return peek ? via.Peek(viaRegister) : via.Read(viaRegister);
    }
}
