// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.AtariST;

/// <summary>
///  The STE's sampled sound: it reads frames of signed 8-bit samples from memory while the video is blank between
///  lines, and gives them to two converters, left and right, at one of four rates.
/// </summary>
/// <remarks>
///  <para>
///   A frame runs from its start address to the byte before its end address. Those a program writes wait until the
///   frame that plays has ended, so that the next follows without a gap, and take effect at once when none does. A
///   stereo word is a sample for the left in its high byte and one for the right in its low; a mono one is two samples,
///   the high byte's first, each for both [1].
///  </para>
///  <para>
///   Four words are read ahead. The sound is over, for the 68901, when a frame's last word has been read, up to eight
///   samples before the last is heard, and then for a moment also when the frame repeats [1]. That moment is taken as
///   one of memory's slots. The 68901 sees it in two places: the monochrome monitor's line is inverted while sound
///   plays, and timer A's input is high, but only from the eighth clock of 2 MHz after it starts, through a shift
///   register that a pause clears [2].
///  </para>
///  <para>
///   A read takes one slot that the video doesn't use, of those from the end of the display to the end of the line, in
///   every line of the frame. That the words that were read ahead are lost when a program stops the sound, and that the
///   converters then go to 0, are the model's reading. The filters after the converters, a switched one at 0.4 of the
///   sample rate and a fixed one at 16 kHz [1], are left out.
///  </para>
///  <para>
///   References: [1] <em>STE Developer Addendum</em> (Atari, 25 May 1989), "STE Digitized Sound"; [2] schematic
///   C300780-001 of the STE (Atari, 3 October 1989), sheet 2.
///  </para>
/// </remarks>
public sealed class StSampledSound
{
    private const int Enabled = 1;
    private const int Repeats = 2;
    private const byte ControlBits = 3;
    private const byte Mono = 0x80;
    private const byte ModeBits = 0x83;
    private const uint AddressMask = 0x3F_FFFE;
    private const int FirstInFirstOut = 4;

    // The clocks of the 8.01 MHz oscillator in a sample at the highest rate, 50,066 Hz.
    private const int ShortestSample = 160;

    // The slots in the eight 2 MHz clocks that timer A's input comes after the sound starts.
    private const int TimerSlots = 8;

    private readonly StMemoryController _memory;
    private readonly Queue<ushort> _words = new(FirstInFirstOut);
    private uint _frameEnd;

    // A repeated frame's start waits for the slot after the last one's end.
    private bool _restarts;
    private int _activeSlots;

    // The clocks left of the sample that is heard, and a mono word's second sample while that waits.
    private int _sampleClocks;
    private sbyte? _second;

    /// <summary>
    ///  Creates the sound.
    /// </summary>
    /// <param name="memory">The memory it reads.</param>
    internal StSampledSound(StMemoryController memory) => _memory = memory;

    /// <summary>
    ///  Gets the control register, <c>$FF8901</c>: bit 0 plays, and bit 1 repeats the frame.
    /// </summary>
    public byte Control { get; private set; }

    /// <summary>
    ///  Gets the mode register, <c>$FF8921</c>: bit 7 is mono, and bits 1 and 0 the rate, 0 for 6,258 Hz and twice that
    ///  for each step.
    /// </summary>
    public byte Mode { get; private set; }

    /// <summary>
    ///  Gets the address the next frame starts at, <c>$FF8903</c> to <c>$FF8907</c>.
    /// </summary>
    public uint Start { get; private set; }

    /// <summary>
    ///  Gets the address after the next frame's last byte, <c>$FF890F</c> to <c>$FF8913</c>.
    /// </summary>
    public uint End { get; private set; }

    /// <summary>
    ///  Gets the address of the next word to read, <c>$FF8909</c> to <c>$FF890D</c>.
    /// </summary>
    public uint Address { get; private set; }

    /// <summary>
    ///  Gets whether a frame is being read.
    /// </summary>
    public bool IsActive { get; private set; }

    /// <summary>
    ///  Gets whether a video slot can be passed without clocking the sampled sound.
    /// </summary>
    internal bool IsIdle => !IsActive && !_restarts && Control == 0;

    /// <summary>
    ///  Gets the level on the 68901's timer A input.
    /// </summary>
    internal bool TimerInput => IsActive && _activeSlots >= TimerSlots;

    /// <summary>
    ///  Gets the left converter's sample.
    /// </summary>
    public sbyte Left { get; private set; }

    /// <summary>
    ///  Gets the right converter's sample.
    /// </summary>
    public sbyte Right { get; private set; }

    /// <summary>
    ///  Stops the sound and clears the registers, as the reset line does.
    /// </summary>
    internal void Reset()
    {
        Stop();
        Control = Mode = 0;
        Start = End = Address = _frameEnd = 0;
    }

    /// <summary>
    ///  Reads one of the registers.
    /// </summary>
    /// <param name="offset">Its address, less <c>$FF8900</c>.</param>
    /// <returns>The value; unused bits read as 0, and a register that isn't there as 1s.</returns>
    internal byte Read(int offset) => offset switch
    {
        0x01 => Control,
        0x03 => (byte)(Start >> 16),
        0x05 => (byte)(Start >> 8),
        0x07 => (byte)Start,
        0x09 => (byte)(Address >> 16),
        0x0B => (byte)(Address >> 8),
        0x0D => (byte)Address,
        0x0F => (byte)(End >> 16),
        0x11 => (byte)(End >> 8),
        0x13 => (byte)End,
        0x20 => 0,
        0x21 => Mode,
        _ => 0xFF
    };

    /// <summary>
    ///  Writes one of the registers.
    /// </summary>
    /// <param name="offset">Its address, less <c>$FF8900</c>.</param>
    /// <param name="value">The value.</param>
    internal void Write(int offset, byte value)
    {
        switch (offset)
        {
            case 0x01:
                Control = (byte)(value & ControlBits);
                if ((value & Enabled) == 0) { Stop(); }
                else if (!IsActive && !_restarts) { StartFrame(); }
                return;
            case 0x03:
            case 0x05:
            case 0x07:
                Start = WithByte(Start, 0x07 - offset, value);
                break;
            case 0x0F:
            case 0x11:
            case 0x13:
                End = WithByte(End, 0x13 - offset, value);
                break;
            case 0x21:
                Mode = (byte)(value & ModeBits);
                return;
            default:
                return;
        }

        if (!IsActive) { LoadFrame(); }
    }

    /// <summary>
    ///  Runs one of memory's slots.
    /// </summary>
    /// <param name="canRead">Whether the slot can be the sound's.</param>
    internal void Slot(bool canRead)
    {
        if (_restarts)
        {
            _restarts = false;
            StartFrame();
            return;
        }

        if (!IsActive) { return; }
        _activeSlots++;
        if (!canRead || _words.Count == FirstInFirstOut) { return; }
        _words.Enqueue(_memory.Read(Address));
        Address = (Address + 2) & AddressMask;
        if (Address != _frameEnd) { return; }
        IsActive = false;
        LoadFrame();
        if ((Control & Repeats) != 0) { _restarts = true; }
        else { Control = 0; }
    }

    /// <summary>
    ///  Runs the converters.
    /// </summary>
    /// <param name="clocks">The clocks of the 8.01 MHz oscillator, at most the shortest sample's.</param>
    internal void Advance(int clocks)
    {
        _sampleClocks -= clocks;
        if (_sampleClocks > 0) { return; }
        if (_second is { } second)
        {
            _second = null;
            Left = Right = second;
        }
        else if (_words.TryDequeue(out ushort word))
        {
            Left = (sbyte)(word >> 8);
            Right = (sbyte)word;
            if ((Mode & Mono) != 0)
            {
                _second = Right;
                Right = Left;
            }
        }
        else
        {
            // Between a frame's words the converters hold their last sample.
            if (!IsActive && !_restarts) { Left = Right = 0; }
            _sampleClocks = 0;
            return;
        }

        _sampleClocks += ShortestSample << (3 - (Mode & 3));
    }

    private void StartFrame()
    {
        LoadFrame();
        IsActive = true;
        _activeSlots = 0;
    }

    private void LoadFrame()
    {
        Address = Start;
        _frameEnd = End;
    }

    private void Stop()
    {
        IsActive = _restarts = false;
        _words.Clear();
        _second = null;
        _sampleClocks = 0;
        Left = Right = 0;
        LoadFrame();
    }

    // Sets the high, middle or low byte of an address, which is 4, 2 or 0 bytes before the last.
    private static uint WithByte(uint address, int before, byte value)
    {
        int shift = before * 4;
        return ((address & ~(0xFFu << shift)) | ((uint)value << shift)) & AddressMask;
    }
}
