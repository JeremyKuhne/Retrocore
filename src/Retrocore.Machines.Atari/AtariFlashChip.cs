// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Atari;

/// <summary>
///  A flash memory chip of AMD's 5-volt kind, which a cartridge's program erases and writes by commands: the Am29F010B
///  (128 KB) or the Am29F040B (512 KB), as their data sheets describe them.
/// </summary>
/// <remarks>
///  <para>
///   A command starts with $AA written to $555 and $55 to $2AA, where only the low eleven address bits count, so the
///   first chips' $5555 and $2AAA do too. While the chip works, reads give its status in place of its contents: bit 7
///   the inverse of the byte's own (0 while erasing), bit 6 the other way around at each read, bit 5 set once a write
///   has failed, and bit 3 set once an erase no longer takes more sectors.
///  </para>
///  <para>
///   Times are the data sheets' typical ones. Suspending an erase isn't implemented, and no sector is protected.
///  </para>
/// </remarks>
internal sealed class AtariFlashChip
{
    private const byte Manufacturer = 0x01;

    // The commands, and the unlocking writes before them.
    private const int UnlockAddress1 = 0x555;
    private const int UnlockAddress2 = 0x2AA;
    private const byte Unlock1 = 0xAA;
    private const byte Unlock2 = 0x55;
    private const byte Program = 0xA0;
    private const byte Erase = 0x80;
    private const byte EraseChip = 0x10;
    private const byte EraseSector = 0x30;
    private const byte Autoselect = 0x90;
    private const byte ResetCommand = 0xF0;

    // In cycles of the NTSC machine, 1.79 a microsecond: 7 us to write a byte, 300 us before a write fails, 50 us for
    // more sectors to erase, and 1 s to erase each.
    private const int ProgramCycles = 13;
    private const int FailureCycles = 537;
    private const int EraseWindowCycles = 89;
    private const int EraseCycles = 1_789_773;

    private readonly Memory<byte> _contents;
    private readonly byte _device;
    private readonly int _sectorSize;
    private readonly int _chipEraseCycles;

    private AtariFlashState _state;
    private bool _identifying;

    // The unlocking writes seen, 0 to 2, and whether they follow the erase command's first half.
    private int _unlocked;
    private bool _erasePending;

    // The cycle the state ends at.
    private long _until;

    // Bit 7 of the byte being written, inverted, and the bit that toggles.
    private byte _inverse;
    private byte _toggle;

    // The sectors to erase, a bit each.
    private uint _sectors;

    /// <summary>
    ///  Constructs a chip.
    /// </summary>
    /// <param name="contents">Its contents, which it writes: 128 KB for an Am29F010B, 512 KB for an Am29F040B.</param>
    public AtariFlashChip(Memory<byte> contents)
    {
        _contents = contents;
        bool small = contents.Length == 0x20000;
        _device = small ? (byte)0x20 : (byte)0xA4;
        _sectorSize = contents.Length / 8;

        // The Am29F010B erases whole in a sector's time.
        _chipEraseCycles = small ? EraseCycles : 8 * EraseCycles;
    }

    /// <summary>
    ///  Returns the chip to reading its contents, as power-on does. What it was doing is lost.
    /// </summary>
    public void Reset()
    {
        _state = AtariFlashState.Reading;
        _identifying = false;
        Relock();
    }

    /// <summary>
    ///  Reads the chip as the bus does.
    /// </summary>
    /// <param name="offset">The offset in the chip.</param>
    /// <param name="cycle">The machine's cycle.</param>
    /// <returns>The byte, or the chip's status or identification.</returns>
    public byte Read(int offset, long cycle)
    {
        Update(cycle);
        if (_state is AtariFlashState.Reading or AtariFlashState.ProgramReady)
        {
            // The first two are the identification, and the third says that the sector isn't protected.
            if (!_identifying) { return _contents.Span[offset]; }
            return (offset & 0x43) switch
            {
                0 => Manufacturer,
                1 => _device,
                _ => 0
            };
        }

        _toggle ^= 0x40;
        return _state switch
        {
            AtariFlashState.Failing => (byte)(_inverse | _toggle | (cycle >= _until ? 0x20 : 0)),
            AtariFlashState.Programming => (byte)(_inverse | _toggle),
            AtariFlashState.Erasing => (byte)(_toggle | 0x08),
            _ => _toggle
        };
    }

    /// <summary>
    ///  Writes the chip, which takes commands.
    /// </summary>
    /// <param name="offset">The offset in the chip.</param>
    /// <param name="value">The value.</param>
    /// <param name="cycle">The machine's cycle.</param>
    public void Write(int offset, byte value, long cycle)
    {
        Update(cycle);
        switch (_state)
        {
            case AtariFlashState.Reading:
                Command(offset, value, cycle);
                break;
            case AtariFlashState.ProgramReady:
                Store(offset, value, cycle);
                break;
            case AtariFlashState.Failing when cycle >= _until && value == ResetCommand:
                Reset();
                break;
            case AtariFlashState.EraseWindow when value == EraseSector:
                AddSector(offset, cycle);
                break;
            case AtariFlashState.EraseWindow:
                Reset();
                break;
        }
    }

    private void Command(int offset, byte value, long cycle)
    {
        int address = offset & 0x7FF;
        if (_unlocked == 0 && address == UnlockAddress1 && value == Unlock1)
        {
            _unlocked = 1;
            return;
        }

        if (_unlocked == 1 && address == UnlockAddress2 && value == Unlock2)
        {
            _unlocked = 2;
            return;
        }

        // Any other write ends the command, and a wrong one returns the chip to reading.
        bool unlocked = _unlocked == 2;
        bool erase = _erasePending;
        Relock();
        _identifying = false;
        if (!unlocked) { return; }
        if (erase && value == EraseSector)
        {
            _sectors = 0;
            AddSector(offset, cycle);
            return;
        }

        if (address != UnlockAddress1) { return; }
        switch (value)
        {
            case EraseChip when erase:
                _contents.Span.Fill(0xFF);
                _state = AtariFlashState.Erasing;
                _until = cycle + _chipEraseCycles;
                break;
            case Program when !erase:
                _state = AtariFlashState.ProgramReady;
                break;
            case Erase when !erase:
                _erasePending = true;
                break;
            case Autoselect when !erase:
                _identifying = true;
                break;
        }
    }

    // Writing clears bits; only an erase sets them.
    private void Store(int offset, byte value, long cycle)
    {
        ref byte stored = ref _contents.Span[offset];
        stored &= value;
        bool failed = stored != value;
        _state = failed ? AtariFlashState.Failing : AtariFlashState.Programming;
        _until = cycle + (failed ? FailureCycles : ProgramCycles);
        _inverse = (byte)(~value & 0x80);
    }

    private void AddSector(int offset, long cycle)
    {
        _sectors |= 1u << (offset / _sectorSize);
        _state = AtariFlashState.EraseWindow;
        _until = cycle + EraseWindowCycles;
    }

    // Ends what the chip had finished by a cycle.
    private void Update(long cycle)
    {
        if (_state == AtariFlashState.EraseWindow && cycle >= _until)
        {
            int count = 0;
            for (int sector = 0; sector < 8; sector++)
            {
                if ((_sectors & (1u << sector)) == 0) { continue; }
                _contents.Span.Slice(sector * _sectorSize, _sectorSize).Fill(0xFF);
                count++;
            }

            _state = AtariFlashState.Erasing;
            _until += (long)count * EraseCycles;
        }

        if (_state is AtariFlashState.Programming or AtariFlashState.Erasing && cycle >= _until)
        {
            _state = AtariFlashState.Reading;
        }
    }

    private void Relock()
    {
        _unlocked = 0;
        _erasePending = false;
    }
}
