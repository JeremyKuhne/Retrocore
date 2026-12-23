// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Atari;

/// <summary>
///  The Winbond W29C020 (256 KB), the flash memory chip of the 256 KB SIC! cartridge, as its data sheets describe it
///  (February 1998, and the W29C020C's of December 2000).
/// </summary>
/// <remarks>
///  <para>
///   Unlike AMD's (<see cref="AtariFlashChip"/>), it writes a page of 128 bytes at a time and erases it as it does. A
///   program loads the page's bytes, each within 200 microseconds of the last, and the chip then writes them, with $FF
///   for those not loaded. A command starts with $AA written to $5555 and $55 to $2AAA, fifteen address bits counting,
///   and the page's bytes follow $A0. That is the protection it leaves the factory with; a program can turn it off, and
///   any write then starts a page. A command's writes too must each come within 200 microseconds of the last, as the
///   data sheets' diagrams have it; one that stops is dropped here.
///  </para>
///  <para>
///   From the first byte loaded until the page is written, reads give the last byte's bit 7 inverted and bit 6 the other
///   way around at each read. The data sheets promise that only once the loading is over, and say nothing of the other
///   bits, which are 0 here. A page takes 5 ms, by the
///   data sheets' 39 microseconds a byte, and the whole chip 50 ms to erase. Bytes for another page than the first one's
///   go in the first one's, though the data sheets don't allow them.
///  </para>
///  <para>
///   A program can lock the first and last 8 KB for good, which then don't change, and the chip then doesn't erase as a
///   whole. Here a lock lasts as long as the cartridge is loaded.
///  </para>
/// </remarks>
internal sealed class AtariPageFlashChip : IAtariFlashChip
{
    /// <summary>
    ///  The chip's size in bytes.
    /// </summary>
    public const int Size = 0x40000;

    private const byte Manufacturer = 0xDA;
    private const byte Device = 0x45;
    private const byte Locked = 0xFF;
    private const byte Unlocked = 0xFE;
    private const int PageSize = 128;
    private const int BootBlockSize = 0x2000;

    // The commands, and the unlocking writes before them.
    private const int UnlockAddress1 = 0x5555;
    private const int UnlockAddress2 = 0x2AAA;
    private const byte Unlock1 = 0xAA;
    private const byte Unlock2 = 0x55;
    private const byte LoadPage = 0xA0;
    private const byte Identify = 0x90;
    private const byte EndIdentify = 0xF0;
    private const byte Second = 0x80;

    // The commands after $80 and a second unlocking.
    private const byte EraseChip = 0x10;
    private const byte Unprotect = 0x20;
    private const byte LockBootBlock = 0x40;
    private const byte IdentifySecond = 0x60;

    // In the NTSC machine's cycles, 1.79 of them a microsecond: 200 us for the page's next byte, 5 ms to write it and
    // 50 ms to erase the chip.
    private const int LoadCycles = 358;
    private const int WriteCycles = 8_949;
    private const int EraseCycles = 89_489;

    private readonly Memory<byte> _contents;

    // What the page being loaded held, in case its first byte turns out to begin a command.
    private readonly byte[] _replaced = new byte[PageSize];

    // The unlocking writes seen, 0 to 2; whether $80 was seen before them; and whether the next write says
    // which boot block to lock.
    private int _unlocked;
    private bool _second;
    private bool _locking;

    private bool _identifying;
    private bool _protected = true;
    private bool _firstLocked;
    private bool _lastLocked;

    // Whether a page takes bytes; the cycle until which it does, or a command waits for its next write; the page's
    // offset, or -1 before its first byte; and the cycle the chip works until.
    private bool _loading;
    private long _loadUntil;
    private int _pageOffset = -1;
    private long _busyUntil;

    // The inverted bit 7 of the last byte loaded, and the bit that toggles.
    private byte _inverse;
    private byte _toggle;

    /// <summary>
    ///  Constructs a chip.
    /// </summary>
    /// <param name="contents">Its contents, 256 KB, which it writes.</param>
    public AtariPageFlashChip(Memory<byte> contents)
    {
        if (contents.Length != Size) { throw new ArgumentException("A W29C020 holds 256 KB.", nameof(contents)); }
        _contents = contents;
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The write protection and the boot blocks' locks stay as they are without power.
    ///  </para>
    /// </remarks>
    public void Reset()
    {
        _loading = false;
        _pageOffset = -1;
        _loadUntil = 0;
        _busyUntil = 0;
        _identifying = false;
        Relock();
    }

    /// <inheritdoc/>
    public byte Read(int offset, long cycle)
    {
        Update(cycle);
        if (cycle < _busyUntil || (_loading && _pageOffset >= 0))
        {
            _toggle ^= 0x40;
            return (byte)(_inverse | _toggle);
        }

        if (!_identifying) { return _contents.Span[offset]; }
        return offset switch
        {
            0x00000 => Manufacturer,
            0x00001 => Device,
            0x00002 => _firstLocked ? Locked : Unlocked,
            0x3FFF2 => _lastLocked ? Locked : Unlocked,
            _ => 0
        };
    }

    /// <inheritdoc/>
    public void Write(int offset, byte value, long cycle)
    {
        Update(cycle);
        if (cycle < _busyUntil) { return; }
        if (_loading && _unlocked == 0)
        {
            Load(offset, value, cycle);
            return;
        }

        _loadUntil = cycle + LoadCycles;
        if (_locking)
        {
            _locking = false;
            _firstLocked |= offset == 0 && value == 0x00;
            _lastLocked |= offset == Size - 1 && value == 0xFF;
            _inverse = (byte)(~value & 0x80);
            _busyUntil = cycle + WriteCycles;
            return;
        }

        // Once the chip isn't protected, a write that isn't a command's starts a page. A command's first may be either.
        bool data = !_protected && !_identifying && !_second;
        int address = offset & 0x7FFF;
        if (_unlocked == 0 && address == UnlockAddress1 && value == Unlock1)
        {
            _unlocked = 1;
        }
        else if (_unlocked == 1 && address == UnlockAddress2 && value == Unlock2)
        {
            _unlocked = 2;
            if (_loading) { UndoPage(); }
            return;
        }
        else
        {
            bool command = _unlocked == 2 && address == UnlockAddress1;
            bool second = _second;
            Relock();
            if (command)
            {
                Command(value, second, cycle);
                return;
            }
        }

        if (!data) { return; }
        if (!_loading) { StartPage(cycle); }
        Load(offset, value, cycle);
    }

    private void Command(byte value, bool second, long cycle)
    {
        switch (value)
        {
            case LoadPage when !second:
                _protected = true;
                _identifying = false;
                StartPage(cycle);
                break;
            case Identify when !second:
            case IdentifySecond when second:
                _identifying = true;
                break;
            case EndIdentify when !second:
                _identifying = false;
                break;
            case Second when !second:
                _second = true;
                break;
            case EraseChip when second && !_firstLocked && !_lastLocked:
                _contents.Span.Fill(0xFF);
                _inverse = 0;
                _busyUntil = cycle + EraseCycles;
                break;
            case Unprotect when second:
                _protected = false;
                _inverse = 0;
                _busyUntil = cycle + WriteCycles;
                break;
            case LockBootBlock when second:
                _locking = true;
                break;
        }
    }

    private void StartPage(long cycle)
    {
        _pageOffset = -1;
        _loading = true;
        _loadUntil = cycle + LoadCycles;
    }

    // The contents change at once, as reads by the CPU show the status until the chip has written them.
    private void Load(int offset, byte value, long cycle)
    {
        bool first = _pageOffset < 0;
        if (first) { _pageOffset = offset & ~(PageSize - 1); }
        Span<byte> page = _contents.Span.Slice(_pageOffset, PageSize);
        if (first) { page.CopyTo(_replaced); }
        bool first8K = _pageOffset < BootBlockSize;
        bool last8K = _pageOffset >= Size - BootBlockSize;
        if (!(first8K && _firstLocked) && !(last8K && _lastLocked))
        {
            if (first) { page.Fill(0xFF); }
            page[offset & (PageSize - 1)] = value;
        }

        _inverse = (byte)(~value & 0x80);
        _loadUntil = cycle + LoadCycles;
    }

    private void UndoPage()
    {
        _replaced.CopyTo(_contents.Span[_pageOffset..]);
        _pageOffset = -1;
        _loading = false;
    }

    // Ends what waited for its next write until a cycle: a page is written, and a command dropped.
    private void Update(long cycle)
    {
        if (cycle < _loadUntil) { return; }
        if (_loading && _pageOffset >= 0) { _busyUntil = _loadUntil + WriteCycles; }
        _loading = false;
        _pageOffset = -1;
        Relock();
    }

    private void Relock()
    {
        _unlocked = 0;
        _second = false;
        _locking = false;
    }
}
