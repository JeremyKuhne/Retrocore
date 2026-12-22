// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  Apple's custom real-time clock, with 20 bytes of battery-powered RAM or 256: a count of seconds and the RAM, read
///  and written over a three-wire serial interface.
/// </summary>
/// <remarks>
///  <para>
///   While the chip is enabled each bit clocked in is part of a command or of the data written, high bit first, and
///   each clocked out is part of the data read; disabling it abandons a transfer [1]. The commands are:
///  </para>
///  <list type="bullet">
///   <item>
///    <description>
///     <c>z00xnn01</c>: byte n of the seconds, 0 the lowest. The document gives only x = 0 [1]; the Macintosh's ROMs
///     read the seconds both ways, to compare the two, and give up on the clock when they never match (the 128K's at
///     <c>$404F8E</c>, the Plus's at <c>$40FD46</c>).
///    </description>
///   </item>
///   <item>
///    <description>
///     <c>00110001</c> and <c>00110101</c>: the test and write-protect registers, write only [1].
///    </description>
///   </item>
///   <item>
///    <description>
///     <c>z1aaaa01</c> and <c>z010aa01</c>: on the part with 20 bytes, bytes <c>$00</c>-<c>$0F</c> and
///     <c>$10</c>-<c>$13</c> of its RAM [1]; on the part with 256, which has them too [3], <c>$10</c>-<c>$1F</c> and
///     <c>$08</c>-<c>$0B</c>.
///    </description>
///   </item>
///   <item>
///    <description>
///     <c>z0111aaa</c>, then <c>0aaaaa00</c>: on the part with 256, a byte by the high three bits of its address and
///     then the low five [2].
///    </description>
///   </item>
///  </list>
///  <para>
///   A set high bit z reads. While bit 7 of the write-protect register is set, only that register can be written.
///  </para>
///  <para>
///   No document found says where the earlier part's 20 bytes are in the 256. The Macintosh Plus's ROM shows it: where
///   it finds the larger RAM not set up, at <c>$40FD1A</c>, it clears all but <c>$08</c>-<c>$1F</c>, which hold its own
///   mark at <c>$0C</c> and the 20; and System 6.0.8 reads the 17th of them at <c>$08</c>. So the five bits that a
///   one-byte command has for the address are the address.
///  </para>
///  <para>
///   Not modeled: the test register.
///  </para>
///  <para>
///   References: [1] <i>Inside Macintosh</i>, volume III (Apple, 1985), "The Real-Time Clock", pages III-36 to III-38;
///   [2] no document found gives the command for the larger RAM, and it is taken from the Apple IIgs's ROM 01, whose
///   battery RAM routine is at <c>$FF7BB5</c>; [3] <i>Inside Macintosh</i>, volume IV (Apple, 1986), "The Macintosh
///   Plus Hardware".
///  </para>
/// </remarks>
public sealed partial class MacRealTimeClock
{
    private const int SmallRamSize = 20;
    private const int LargeRamSize = 256;

    private readonly byte[] _ram;
    private Phase _phase;
    private byte _command;
    private int _address;
    private int _shift;
    private int _bits;
    private bool _enabled;

    /// <summary>
    ///  Creates the clock, its seconds and RAM 0.
    /// </summary>
    /// <param name="isExtended">Whether it is the part with 256 bytes of RAM, else the one with 20.</param>
    public MacRealTimeClock(bool isExtended = true) => _ram = new byte[isExtended ? LargeRamSize : SmallRamSize];

    /// <summary>
    ///  Gets the battery-powered RAM, 256 bytes or 20.
    /// </summary>
    public Span<byte> Ram => _ram;

    /// <summary>
    ///  Gets or sets the count of seconds. Apple's systems count from the start of 1904.
    /// </summary>
    public uint Seconds { get; set; }

    /// <summary>
    ///  Gets whether the write-protect register keeps every other register from being written.
    /// </summary>
    public bool WriteProtected { get; private set; }

    /// <summary>
    ///  Gets or sets whether the chip is enabled, its enable line low. A change starts a new command.
    /// </summary>
    public bool Enabled
    {
        get => _enabled;
        set
        {
            if (value == _enabled) { return; }
            _enabled = value;
            _phase = Phase.Command;
            _bits = 0;
        }
    }

    /// <summary>
    ///  Counts a second.
    /// </summary>
    public void Tick() => Seconds++;

    /// <summary>
    ///  Clocks a bit into the chip.
    /// </summary>
    /// <param name="bit">The bit.</param>
    public void ClockIn(bool bit)
    {
        if (!_enabled || _phase == Phase.Done || (_phase == Phase.Data && IsRead)) { return; }
        _shift = ((_shift << 1) | (bit ? 1 : 0)) & 0xFF;
        if (++_bits < 8) { return; }

        _bits = 0;
        byte value = (byte)_shift;
        switch (_phase)
        {
            case Phase.Command:
                _command = value;
                _phase = IsExtended ? Phase.Address : Phase.Data;
                break;
            case Phase.Address:
                _address = ((_command & 7) << 5) | ((value >> 2) & 0x1F);
                _phase = Phase.Data;
                break;
            case Phase.Data:
                Store(value);
                _phase = Phase.Done;
                break;
        }

        if (_phase == Phase.Data && IsRead) { _shift = Fetch(); }
    }

    /// <summary>
    ///  Clocks a bit out of the chip.
    /// </summary>
    /// <returns>The bit, or true when the chip has none to give and leaves the line high.</returns>
    public bool ClockOut()
    {
        if (!_enabled || _phase != Phase.Data || !IsRead) { return true; }
        bool bit = (_shift & 0x80) != 0;
        _shift <<= 1;
        if (++_bits == 8)
        {
            _bits = 0;
            _phase = Phase.Done;
        }

        return bit;
    }

    private bool IsRead => (_command & 0x80) != 0;

    private bool IsExtended => _ram.Length == LargeRamSize && (_command & 0x78) == 0x38;

    // The byte of RAM a one-byte command names, or -1 for any other command. The smaller part's first 16 are 1aaaa.
    private int ShortAddress => (_command & 0x43) != 0x41 && (_command & 0x73) != 0x21
        ? -1
        : _ram.Length == LargeRamSize
            ? (_command >> 2) & 0x1F
            : ((_command & 0x40) != 0 ? 0 : 0x10) | ((_command >> 2) & ((_command & 0x40) != 0 ? 0x0F : 3));

    private bool IsSeconds => (_command & 0x63) == 0x01;

    private int SecondsShift => ((_command >> 2) & 3) * 8;

    private byte Fetch()
    {
        if (IsExtended) { return _ram[_address]; }
        if (ShortAddress is >= 0 and int address) { return _ram[address]; }
        return IsSeconds ? (byte)(Seconds >> SecondsShift) : (byte)0;
    }

    private void Store(byte value)
    {
        if (_command == 0x35)
        {
            WriteProtected = (value & 0x80) != 0;
            return;
        }

        if (WriteProtected) { return; }
        if (IsExtended) { _ram[_address] = value; }
        else if (ShortAddress is >= 0 and int address) { _ram[address] = value; }
        else if (IsSeconds) { Seconds = (Seconds & ~(0xFFu << SecondsShift)) | ((uint)value << SecondsShift); }
    }
}
