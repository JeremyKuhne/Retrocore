// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  Apple's custom real-time clock, the part with 256 bytes of battery-powered RAM: a count of seconds and the RAM,
///  read and written over a three-wire serial interface.
/// </summary>
/// <remarks>
///  <para>
///   While the chip is enabled each bit clocked in is part of a command or of the data written, high bit first, and
///   each clocked out is part of the data read; disabling it abandons a transfer [1]. The commands are:
///  </para>
///  <list type="bullet">
///   <item>
///    <description>
///     <c>z000nn01</c>: byte n of the seconds, 0 the lowest [1].
///    </description>
///   </item>
///   <item>
///    <description>
///     <c>00110001</c> and <c>00110101</c>: the test and write-protect registers, write only [1].
///    </description>
///   </item>
///   <item>
///    <description>
///     <c>z0111aaa</c>, then <c>0aaaaa00</c>: a byte of the 256, by the high three bits of its address and then the
///     low five [2].
///    </description>
///   </item>
///  </list>
///  <para>
///   A set high bit z reads. While bit 7 of the write-protect register is set, only that register can be written.
///  </para>
///  <para>
///   Not modeled: the test register, and the earlier 20-byte chip's one-byte commands for its RAM, <c>z010aa01</c> and
///   <c>z1aaaa01</c> [1], as where that RAM lies in the 256 bytes is still to be found; they read 0 and write nothing.
///  </para>
///  <para>
///   References: [1] <i>Inside Macintosh</i>, volume III (Apple, 1985), "The Real-Time Clock", pages III-36 to III-38;
///   [2] no document found gives the command for the larger RAM, and it is taken from the Apple IIgs's ROM 01, whose
///   battery RAM routine is at <c>$FF7BB5</c>.
///  </para>
/// </remarks>
public sealed partial class MacRealTimeClock
{
    private readonly byte[] _ram = new byte[256];
    private Phase _phase;
    private byte _command;
    private int _address;
    private int _shift;
    private int _bits;
    private bool _enabled;

    /// <summary>
    ///  Gets the battery-powered RAM.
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

    private bool IsExtended => (_command & 0x78) == 0x38;

    private bool IsSeconds => (_command & 0x73) == 0x01;

    private int SecondsShift => ((_command >> 2) & 3) * 8;

    private byte Fetch()
    {
        if (IsExtended) { return _ram[_address]; }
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
        else if (IsSeconds) { Seconds = (Seconds & ~(0xFFu << SecondsShift)) | ((uint)value << SecondsShift); }
    }
}
