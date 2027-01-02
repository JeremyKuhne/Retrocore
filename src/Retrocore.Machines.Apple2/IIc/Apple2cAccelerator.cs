// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.States;

namespace Retrocore.Machines.Apple2;

/// <summary>
///  The Apple IIc Plus's accelerator: the cache glue gate array, the CGGA, which runs the 65C02 at 4 MHz while what it
///  reads is in the 8 KB cache, and at the machine's 1.02 MHz for everything else.
/// </summary>
/// <remarks>
///  <para>
///   A read of RAM or ROM that is in the cache takes a quarter of a microsecond. One that is not waits for the
///   machine's clock and puts the byte there. A write goes to the cache and to memory; the processor goes on meanwhile
///   unless another write comes within 12 of its cycles [1 ch. 11]. The switches and the ports are never in the cache.
///  </para>
///  <para>
///   An access to a slow port's registers keeps the processor at 1.02 MHz for 50 ms, and one to the speaker or to
///   <c>$C070</c> for 5 ms [2 part 2]. The ports are 1, 2, 5 and 6 unless a program changes them.
///  </para>
///  <para>
///   Apple documents the registers only as its firmware's calls [1 app. H]. The ROM, at <c>$FD00</c> in the second
///   bank, shows them at <c>$C05A</c> to <c>$C05F</c>: four writes of <c>$5A</c> to <c>$C05A</c> unlock them and one of
///   <c>$A5</c> locks them, another value there turns the accelerator off, and a write to <c>$C05B</c> turns it on.
///   <c>$C05C</c> has a 1 for each part that is slow, in bit 0 the speaker and in bits 1 to 7 the ports: the ROM's own
///   <c>$67</c> has to be so, and the word that [2] gives to speed up ports 1 and 2 is <c>$61</c>, though the table of
///   the word in [1] has the ports from bit 0, the speaker in bit 7 and 1 for fast. Bit 6 of <c>$C05F</c> is the
///   paddles'. What the ROM writes to <c>$C05D</c> and <c>$C05E</c> does nothing here.
///  </para>
///  <para>
///   The cache is taken to have a place for each value of an address's low 13 bits, from its two chips of 8 KB, one
///   with the bytes and the other saying where they came from. The bytes themselves always come from memory here, which
///   is the same, as every write reaches both.
///  </para>
///  <para>
///   References: [1] <em>Apple IIc Technical Reference Manual</em>, second edition (Apple, 1989). [2] <em>IIc Plus
///   Preliminary Reference</em> (Apple, November 1988).
///  </para>
/// </remarks>
[Stateful]
public sealed partial class Apple2cAccelerator
{
    private const int CacheSize = 0x2000;
    private const byte SlowParts = 0x67;
    private const byte Speaker = 0x01;
    private const byte Paddles = 0x40;
    private const byte Unlock = 0x5A;
    private const byte Lock = 0xA5;
    private const int UnlockWrites = 4;

    // The machine's cycles in 50 and 5 milliseconds.
    private const ulong PortCycles = Apple2Machine.ReferenceHertz / 20;
    private const ulong SoundCycles = Apple2Machine.ReferenceHertz / 200;

    // A cycle of 16 MHz over 4 and the machine's of 14.318 MHz over 14, in 88ths of the latter's clock.
    private const int FastTime = 315;
    private const int BusTime = 14 * 88;

    // The processor's cycles that a write to memory takes, which the next one waits for.
    private const int WriteCycles = 12;

    private readonly int[] _tags = new int[CacheSize];
    private int _unlocking;
    private bool _isUnlocked;
    private byte _slowParts;
    private bool _arePaddlesSlow;
    private ulong _slowUntil;
    private int _time;
    private int _sinceWrite;

    /// <summary>
    ///  Creates the accelerator as a reset leaves it.
    /// </summary>
    internal Apple2cAccelerator() => Reset();

    /// <summary>
    ///  Gets whether it is on. Escape held through a reset has the ROM turn it off.
    /// </summary>
    public bool IsEnabled { get; private set; }

    /// <summary>
    ///  Gets whether the processor runs from the cache now: it is on, and no slow part was in use just before.
    /// </summary>
    /// <param name="cycle">The machine's cycle.</param>
    /// <returns>Whether it does.</returns>
    internal bool IsFast(ulong cycle) => IsEnabled && cycle >= _slowUntil;

    /// <summary>
    ///  Turns it on with its usual parts slow, its registers locked and the cache empty.
    /// </summary>
    internal void Reset()
    {
        IsEnabled = true;
        _isUnlocked = false;
        _unlocking = 0;
        _slowParts = SlowParts;
        _arePaddlesSlow = true;
        _slowUntil = 0;
        _time = 0;
        _sinceWrite = WriteCycles;
        Array.Fill(_tags, -1);
    }

    /// <summary>
    ///  Turns it off until the next reset, as a program can.
    /// </summary>
    public void TurnOff() => IsEnabled = false;

    /// <summary>
    ///  Follows a write to one of its registers, which the machine's switches at the same addresses see too.
    /// </summary>
    /// <param name="address">The address, <c>$C05A</c>-<c>$C05F</c>.</param>
    /// <param name="value">The byte.</param>
    internal void Write(ushort address, byte value)
    {
        if (address == 0xC05A && value is Unlock or Lock)
        {
            _unlocking = value == Unlock ? _unlocking + 1 : 0;
            _isUnlocked = value == Unlock && (_isUnlocked || _unlocking >= UnlockWrites);
            return;
        }

        _unlocking = 0;
        if (!_isUnlocked) { return; }
        switch (address)
        {
            case 0xC05A:
                TurnOff();
                break;
            case 0xC05B:
                IsEnabled = true;
                break;
            case 0xC05C:
                _slowParts = value;
                break;
            case 0xC05F:
                _arePaddlesSlow = (value & Paddles) != 0;
                break;
        }
    }

    /// <summary>
    ///  Gets how many of the machine's cycles go by with one of the processor's.
    /// </summary>
    /// <param name="address">The address that the processor's cycle used.</param>
    /// <param name="isWrite">Whether it was a write.</param>
    /// <param name="place">
    ///  Which of the memories at the address it was, or -1 for one that is not cached: the switches and the ports.
    /// </param>
    /// <param name="now">The machine's cycle.</param>
    /// <returns>None to two.</returns>
    internal int Pass(ushort address, bool isWrite, int place, ulong now)
    {
        if (!IsFast(now))
        {
            Slow(address, now);
            _time = 0;
            return 1;
        }

        _sinceWrite = Math.Min(_sinceWrite + 1, WriteCycles);
        bool waits;
        if (place < 0)
        {
            Slow(address, now);
            waits = true;
        }
        else
        {
            ref int tag = ref _tags[address & (CacheSize - 1)];
            int from = (place << 3) | (address >> 13);
            waits = isWrite ? _sinceWrite < WriteCycles : tag != from;
            tag = from;
            if (isWrite) { _sinceWrite = 0; }
        }

        if (waits)
        {
            // The rest of the cycle that the machine is in, and the one that the access has.
            int cycles = _time == 0 ? 1 : 2;
            _time = 0;
            return cycles;
        }

        _time += FastTime;
        if (_time < BusTime) { return 0; }
        _time -= BusTime;
        return 1;
    }

    private void Slow(ushort address, ulong now)
    {
        ulong cycles = 0;
        if (address is >= 0xC030 and <= 0xC03F && (_slowParts & Speaker) != 0) { cycles = SoundCycles; }
        else if (address == 0xC070 && _arePaddlesSlow) { cycles = SoundCycles; }
        else if (address is >= 0xC090 and <= 0xC0FF && (_slowParts & (1 << ((address >> 4) & 7))) != 0)
        {
            cycles = PortCycles;
        }

        if (cycles != 0) { _slowUntil = Math.Max(_slowUntil, now + cycles); }
    }
}
