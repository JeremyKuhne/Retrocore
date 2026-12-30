// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Cpu.M6800;
using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Coleco;

/// <summary>
///  The disk drive's 6801's external bus: 1K of RAM, the WD2793's registers and its 4K firmware.
/// </summary>
/// <remarks>
///  <para>
///   As MAME 0.289's <c>fdc.cpp</c> maps it: the RAM is written at <c>$0400-$07FF</c> and read at <c>$1400-$17FF</c>;
///   the WD2793's status reads at <c>$0800</c>, its command writes at <c>$1800</c>, its track register at
///   <c>$2800</c> (read) and <c>$3800</c> (write), its sector register at <c>$4800</c> and <c>$5800</c>, and its data
///   register at <c>$6800</c> and <c>$7800</c>, each over the 1K above it. A read in <c>$6C00-$6FFF</c> takes the data
///   register and puts it in the RAM at the address's low ten bits, and a read in <c>$7C00-$7FFF</c> writes the RAM's
///   byte there to the data register, so the firmware moves a sector with one load a byte. The firmware is at
///   <c>$8000</c>, repeated up to <c>$FFFF</c>.
///  </para>
/// </remarks>
public sealed class AdamDiskBus : IBus<ushort, byte>, IM6801PeekBus
{
    /// <summary>
    ///  The firmware's size.
    /// </summary>
    public const int RomSize = 0x1000;

    private readonly byte[] _ram = new byte[0x400];
    private readonly byte[] _rom;
    private readonly WesternDigitalFloppyDiskController _chip;
    private readonly AdamDiskPins _pins;
    private M6801Microcomputer<AdamDiskBus, AdamDiskPins>? _processor;

    /// <summary>
    ///  Creates the bus.
    /// </summary>
    /// <param name="rom">The firmware, 4K.</param>
    /// <param name="chip">The WD2793.</param>
    /// <param name="pins">The 6801's pins.</param>
    internal AdamDiskBus(ReadOnlySpan<byte> rom, WesternDigitalFloppyDiskController chip, AdamDiskPins pins)
    {
        if (rom.Length != RomSize) { throw new ArgumentException("The disk drive's firmware is 4K.", nameof(rom)); }
        _rom = rom.ToArray();
        _chip = chip;
        _pins = pins;
    }

    /// <summary>
    ///  Gets the RAM.
    /// </summary>
    public Span<byte> Ram => _ram;

    /// <inheritdoc/>
    public byte Read(ushort address)
    {
        if (address >= 0x8000) { return _rom[address & (RomSize - 1)]; }
        int offset = address & 0x3FF;
        switch (address & 0xFC00)
        {
            case 0x0800:
                return ReadStatus();
            case 0x1400:
                return _ram[offset];
            case 0x2800:
                _processor?.ForgetLoop();
                return _chip.Read(1);
            case 0x4800:
                _processor?.ForgetLoop();
                return _chip.Read(2);
            case 0x6800:
                _processor?.ForgetLoop();
                return _chip.Read(3);
            case 0x6C00:
                _processor?.ForgetLoop();
                byte data = _chip.Read(3);
                _ram[offset] = data;
                return data;
            case 0x7C00:
                _processor?.ForgetLoop();
                _chip.Write(3, _ram[offset]);
                return _ram[offset];
            default:
                return 0xFF;
        }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The WD2793's registers read as <see cref="WesternDigitalFloppyDiskController.Peek"/> gives them, and the
    ///   windows at <c>$6C00</c> and <c>$7C00</c> give the data register and the RAM's byte without moving either.
    ///  </para>
    /// </remarks>
    public byte Peek(ushort address)
    {
        if (address >= 0x8000) { return _rom[address & (RomSize - 1)]; }
        return (address & 0xFC00) switch
        {
            0x0800 => _chip.Peek(0),
            0x1400 => _ram[address & 0x3FF],
            0x2800 => _chip.Peek(1),
            0x4800 => _chip.Peek(2),
            0x6800 or 0x6C00 => _chip.Peek(3),
            0x7C00 => _ram[address & 0x3FF],
            _ => 0xFF
        };
    }

    /// <inheritdoc/>
    public void Write(ushort address, byte value)
    {
        if ((address & 0xFC00) != 0x0400 || _ram[address & 0x3FF] != value) { _processor?.ForgetLoop(); }
        switch (address & 0xFC00)
        {
            case 0x0400:
                _ram[address & 0x3FF] = value;
                break;
            case 0x1800:
                _chip.Write(0, value);
                break;
            case 0x3800:
                _chip.Write(1, value);
                break;
            case 0x5800:
                _chip.Write(2, value);
                break;
            case 0x7800:
                _chip.Write(3, value);
                break;
        }
    }

    /// <summary>
    ///  Connects the drive's 6801, which can sleep.
    /// </summary>
    /// <param name="processor">The 6801.</param>
    internal void Connect(M6801Microcomputer<AdamDiskBus, AdamDiskPins> processor) => _processor = processor;

    // The status stays as it is while no command runs and no drive is selected, as when the firmware waits for work.
    private byte ReadStatus()
    {
        if (_chip.IsBusy || _chip.InterruptRequest || _pins.IsSelected) { _processor?.ForgetLoop(); }
        return _chip.Read(0);
    }
}
