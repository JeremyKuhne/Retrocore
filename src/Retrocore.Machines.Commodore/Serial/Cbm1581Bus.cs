// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;

namespace Retrocore.Machines.Commodore.Serial;

/// <summary>
///  The 1581's memory map, which half of a 74LS139 (U6) decodes from A13 to A15.
/// </summary>
/// <remarks>
///  <para>
///   The service manual's schematic 252380, sheet 1: 8K of RAM at <c>$0000-$1FFF</c>, the 8520A at <c>$4000-$5FFF</c>,
///   the WD1772 at <c>$6000-$7FFF</c> and the 32K ROM at <c>$8000-$FFFF</c>; the decoder's output for
///   <c>$2000-$3FFF</c> goes nowhere. Each chip repeats its registers through its 8K. An address that nothing answers
///   reads its own high byte, the last byte the bus carried (inferred, as for any 6502's absolute address).
///  </para>
/// </remarks>
public sealed class Cbm1581Bus : IBus<ushort, byte>
{
    private readonly Cbm1581 _drive;

    /// <summary>
    ///  Builds the drive's memory map.
    /// </summary>
    /// <param name="drive">The drive whose chips it reaches.</param>
    internal Cbm1581Bus(Cbm1581 drive) => _drive = drive;

    /// <inheritdoc/>
    public byte Read(ushort address) => Access(address, write: false, value: 0, peek: false);

    /// <inheritdoc/>
    public void Write(ushort address, byte value) => Access(address, write: true, value, peek: false);

    /// <summary>
    ///  Reads without side effects, for the debugger: the CIA shows its inputs as the last cycle left them.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The byte.</returns>
    public byte Peek(ushort address) => Access(address, write: false, value: 0, peek: true);

    private byte Access(ushort address, bool write, byte value, bool peek)
    {
        if (address >= 0x8000) { return _drive.Rom[address & 0x7FFF]; }

        if (address < 0x2000)
        {
            if (write) { _drive.Ram[address] = value; }
            return _drive.Ram[address];
        }

        if (address < 0x4000) { return (byte)(address >> 8); }

        if (address >= 0x6000)
        {
            int controllerRegister = address & 3;
            if (write)
            {
                _drive.Controller.Write(controllerRegister, value);
                return value;
            }

            return peek ? _drive.Controller.Peek(controllerRegister) : _drive.Controller.Read(controllerRegister);
        }

        byte register = (byte)(address & 0x0F);

        // Bringing the inputs up to date can set the CIA's FLAG, so a peek leaves them.
        if (!peek) { _drive.UpdateInputs(); }
        if (write)
        {
            _drive.Cia.Write(register, value);
            _drive.UpdateOutputs();
            return value;
        }

        return peek ? _drive.Cia.Peek(register) : _drive.Cia.Read(register);
    }
}
