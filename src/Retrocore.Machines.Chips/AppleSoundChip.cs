// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  The original Apple Sound Chip, 344S0053 and 344S0063, of the Macintosh II, IIx, IIcx, IIci and SE/30: 2K of memory
///  that is two buffers of samples or four waves, and the registers that play them in two channels.
/// </summary>
/// <remarks>
///  <para>
///   The <em>Guide to the Macintosh Family Hardware</em> [1] gives its modes, memory, rates and interrupts, but no
///   registers. Those are from the code of the SE/30's ROM that plays the startup chord, the beep and the old Sound
///   Driver's sounds [2], and where it leaves them alone, from MAME's emulation [3]. At <c>$000</c> to <c>$7FF</c> is
///   the memory. Then come <c>$800</c> the version, 0; <c>$801</c> the mode: 0 off, 1 the buffers, 2 the waves;
///   <c>$802</c> the control, whose bit 1 is on for stereo; <c>$803</c>, whose bit 7 empties the buffers; <c>$804</c>
///   the buffers' status [3]; <c>$806</c> the volume, in bits 5-7; <c>$807</c> the rate: 0 for 22,255 samples a second [1],
///   2 for 22,050 and 3 for 44,100 [3]; and from <c>$810</c> each wave's place and step, two longwords whose low 24
///   bits count, with 15 bits of fraction [3].
///  </para>
///  <para>
///   In the buffers' mode a write anywhere in a half of the memory puts a sample at the end of its buffer of 1,024: the
///   first half's is the left channel's, or both channels' without stereo. In other modes the memory is written where
///   the address says. A buffer that runs dry goes on with its last sample. The status has a buffer's half empty in bit
///   0 and its full or empty in bit 1, the second buffer's in bits 2 and 3; each is set as the buffer gets there, which
///   interrupts, and a read clears them all and the interrupt [3]; emptying them by <c>$803</c> sets the bits of empty
///   ones without an interrupt [3]. That a buffer interrupts when it is half empty and when it is empty is the guide's
///   [1], and that it also does when it is full, MAME's [3].
///  </para>
///  <para>
///   The waves are 512 samples each. A sample period moves each wave on by its step, and the sample nearest to its
///   place is taken [1]. The four are added in both channels, or the first two in the left and the last two in the
///   right [1]; here each sum is scaled so that it can't overflow. Samples are offset by <c>$80</c>.
///  </para>
///  <para>
///   Left out: the bits that compress samples, the test registers and the wave control register, which hold what is
///   written. What a write to a full buffer does isn't documented; here it is lost.
///  </para>
///  <para>
///   References: [1] <em>Guide to the Macintosh Family Hardware</em>, second edition (Apple, 1990), chapters 3 and 13;
///   [2] the ROM of the Macintosh SE/30, version $97221136, at <c>$5E5A</c> and <c>$2F080</c>; [3] MAME 0.289's
///   <c>src/devices/sound/asc.cpp</c> by R. Belmont (BSD-3-Clause), with its record of what a Macintosh IIci's chip
///   answers Doug Brown's ASCTester.
///  </para>
/// </remarks>
public sealed class AppleSoundChip
{
    /// <summary>
    ///  The size of the chip's memory, in bytes.
    /// </summary>
    public const int MemorySize = 0x800;

    private const int BufferSize = 0x400;
    private const int BufferMask = BufferSize - 1;
    private const int HalfBuffer = BufferSize / 2;
    private const int WaveSize = 0x200;
    private const int WaveMask = WaveSize - 1;
    private const int Waves = 4;

    private const int RegisterCount = 0x30;
    private const int ModeRegister = 1;
    private const int ControlRegister = 2;
    private const int BufferControlRegister = 3;
    private const int StatusRegister = 4;
    private const int VolumeRegister = 6;
    private const int RateRegister = 7;
    private const int FirstWaveRegister = 0x10;

    private const byte BufferMode = 1;
    private const byte WaveMode = 2;
    private const byte Stereo = 2;
    private const byte EmptyBuffers = 0x80;
    private const byte HalfEmpty = 1;
    private const byte FullOrEmpty = 2;
    private const int StatusBits = 2;
    private const int VolumeShift = 5;

    // A wave's place has 24 bits, with 15 of fraction.
    private const uint PlaceMask = 0xFF_FFFF;
    private const int FractionBits = 15;
    private const uint Half = 1 << (FractionBits - 1);

    // The 22,255 Hz rate is the 15.6672 MHz clock's over 704, a line of the classic screen.
    private const ulong MacintoshClock = 15_667_200;
    private const ulong MacintoshPeriod = 704;
    private const ulong CompactDiscRate = 44_100;

    private readonly ulong _ticksPerSecond;
    private readonly byte[] _memory = new byte[MemorySize];
    private readonly byte[] _registers = new byte[RegisterCount];
    private readonly uint[] _places = new uint[Waves];
    private readonly uint[] _steps = new uint[Waves];
    private readonly int[] _next = new int[2];
    private readonly int[] _counts = new int[2];
    private ulong _now;

    // How much of a sample's period has passed, in units of which _period make one; a tick adds _rate.
    private ulong _phase;
    private ulong _rate;
    private ulong _period;

    /// <summary>
    ///  Creates the chip as a reset leaves it, its memory 0.
    /// </summary>
    /// <param name="ticksPerSecond">The rate of the clock that <see cref="RunTo"/> counts.</param>
    /// <exception cref="ArgumentOutOfRangeException"><paramref name="ticksPerSecond"/> is 0.</exception>
    public AppleSoundChip(ulong ticksPerSecond)
    {
        ArgumentOutOfRangeException.ThrowIfZero(ticksPerSecond);
        _ticksPerSecond = ticksPerSecond;
        Reset();
    }

    /// <summary>
    ///  Gets whether the chip requests an interrupt: from a buffer getting half empty, empty or full until the status
    ///  is read.
    /// </summary>
    public bool InterruptRequest { get; private set; }

    /// <summary>
    ///  Gets the volume it gives the amplifiers, 0 to 7.
    /// </summary>
    public int Volume => _registers[VolumeRegister] >> VolumeShift;

    /// <summary>
    ///  Gets the left channel's level, -1 to 1.
    /// </summary>
    public float Left { get; private set; }

    /// <summary>
    ///  Gets the right channel's level, -1 to 1.
    /// </summary>
    public float Right { get; private set; }

    /// <summary>
    ///  Gets the samples that wait in a buffer.
    /// </summary>
    /// <param name="second">Whether it is the second buffer.</param>
    /// <returns>The samples, 0 to 1,024.</returns>
    public int Waiting(bool second) => _counts[second ? 1 : 0];

    /// <summary>
    ///  Resets the chip: its registers are 0, its buffers are empty and it is silent. Its memory keeps what it has.
    /// </summary>
    public void Reset()
    {
        _registers.AsSpan().Clear();
        _places.AsSpan().Clear();
        _steps.AsSpan().Clear();
        ClearBuffers();
        InterruptRequest = false;
        Left = 0;
        Right = 0;
        SetRate();
    }

    /// <summary>
    ///  Plays to a tick.
    /// </summary>
    /// <param name="ticks">The ticks since power-up.</param>
    public void RunTo(ulong ticks)
    {
        if (ticks <= _now) { return; }
        ulong elapsed = ticks - _now;
        _now = ticks;
        _phase += elapsed * _rate;
        while (_phase >= _period)
        {
            _phase -= _period;
            Sample();
        }
    }

    /// <summary>
    ///  Reads a byte.
    /// </summary>
    /// <param name="address">The address; its low 12 bits are used.</param>
    /// <returns>The byte.</returns>
    public byte Read(uint address)
    {
        byte value = Peek(address);
        if ((address & 0xFFF) == MemorySize + StatusRegister)
        {
            _registers[StatusRegister] = 0;
            InterruptRequest = false;
        }

        return value;
    }

    /// <summary>
    ///  Gets the byte that a read would, without clearing the status.
    /// </summary>
    /// <param name="address">The address; its low 12 bits are used.</param>
    /// <returns>The byte; 0 above the registers.</returns>
    public byte Peek(uint address)
    {
        int offset = (int)(address & 0xFFF);
        if (offset < MemorySize) { return _memory[offset]; }
        offset -= MemorySize;
        if (offset >= RegisterCount) { return 0; }
        if (offset < FirstWaveRegister) { return _registers[offset]; }

        uint value = WaveRegister(offset);
        return (byte)(value >> (24 - ((offset & 3) * 8)));
    }

    /// <summary>
    ///  Writes a byte.
    /// </summary>
    /// <param name="address">The address; its low 12 bits are used.</param>
    /// <param name="value">The byte.</param>
    public void Write(uint address, byte value)
    {
        int offset = (int)(address & 0xFFF);
        if (offset < MemorySize)
        {
            if (_registers[ModeRegister] == BufferMode) { Queue(offset / BufferSize, value); }
            else { _memory[offset] = value; }

            return;
        }

        offset -= MemorySize;
        if (offset >= RegisterCount) { return; }
        if (offset >= FirstWaveRegister)
        {
            ref uint register = ref WaveRegister(offset);
            int shift = 24 - ((offset & 3) * 8);
            register = ((register & ~(0xFFu << shift)) | ((uint)value << shift)) & PlaceMask;
            return;
        }

        switch (offset)
        {
            case 0 or StatusRegister:
                break;
            case ModeRegister:
                value &= 3;
                if (value != _registers[ModeRegister]) { ClearBuffers(); }
                _registers[ModeRegister] = value;
                break;
            case BufferControlRegister:
                if ((value & EmptyBuffers) != 0)
                {
                    ClearBuffers();
                    _registers[StatusRegister] |= FullOrEmpty | (FullOrEmpty << StatusBits);
                }

                _registers[BufferControlRegister] = value;
                break;
            case RateRegister:
                _registers[RateRegister] = value;
                SetRate();
                break;
            default:
                _registers[offset] = value;
                break;
        }
    }

    private bool IsStereo => (_registers[ControlRegister] & Stereo) != 0;

    private ref uint WaveRegister(int offset)
    {
        int index = offset - FirstWaveRegister;
        return ref (index & 4) == 0 ? ref _places[index >> 3] : ref _steps[index >> 3];
    }

    private void ClearBuffers()
    {
        _next.AsSpan().Clear();
        _counts.AsSpan().Clear();
    }

    private void SetRate()
    {
        (_rate, _period) = (_registers[RateRegister] & 3) switch
        {
            2 => (CompactDiscRate / 2, _ticksPerSecond),
            3 => (CompactDiscRate, _ticksPerSecond),
            _ => (MacintoshClock, _ticksPerSecond * MacintoshPeriod)
        };

        _phase = 0;
    }

    private void Queue(int buffer, byte value)
    {
        int count = _counts[buffer];
        if (count == BufferSize || (buffer == 1 && !IsStereo)) { return; }

        _memory[(buffer * BufferSize) + ((_next[buffer] + count) & BufferMask)] = value;
        _counts[buffer] = ++count;
        if (count == HalfBuffer) { Clear(buffer, HalfEmpty | FullOrEmpty); }
        else if (count == BufferSize) { Report(buffer, FullOrEmpty); }
        else if (count == 1) { Clear(buffer, FullOrEmpty); }
    }

    private void Clear(int buffer, int status) =>
        _registers[StatusRegister] &= (byte)~(status << (buffer * StatusBits));

    private void Report(int buffer, int status)
    {
        _registers[StatusRegister] |= (byte)(status << (buffer * StatusBits));
        InterruptRequest = true;
    }

    // Plays one sample.
    private void Sample()
    {
        switch (_registers[ModeRegister])
        {
            case BufferMode:
                if (TryTake(0, out float left))
                {
                    Left = left;
                    if (!IsStereo) { Right = left; }
                }

                if (IsStereo && TryTake(1, out float right)) { Right = right; }
                break;
            case WaveMode:
                float first = Wave(0) + Wave(1);
                float second = Wave(2) + Wave(3);
                (Left, Right) = IsStereo
                    ? (first / 2, second / 2)
                    : ((first + second) / Waves, (first + second) / Waves);

                break;
        }
    }

    private bool TryTake(int buffer, out float level)
    {
        int count = _counts[buffer];
        if (count == 0)
        {
            level = 0;
            return false;
        }

        level = Level(_memory[(buffer * BufferSize) + _next[buffer]]);
        _next[buffer] = (_next[buffer] + 1) & BufferMask;
        _counts[buffer] = --count;
        if (count == HalfBuffer - 1)
        {
            Clear(buffer, FullOrEmpty);
            Report(buffer, HalfEmpty);
        }
        else if (count == 0) { Report(buffer, FullOrEmpty); }

        return true;
    }

    private float Wave(int wave)
    {
        uint place = (_places[wave] + _steps[wave]) & PlaceMask;
        _places[wave] = place;
        return Level(_memory[(wave * WaveSize) + (int)((place + Half) >> FractionBits & WaveMask)]);
    }

    private static float Level(byte sample) => (sample - 0x80) / 128f;
}
