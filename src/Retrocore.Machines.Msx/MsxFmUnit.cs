// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Msx;

/// <summary>
///  The FM unit of Yamaha's CX5M: the SFG-01, or the one with the SFG-05's program that Yamaha made of it. A YM2151
///  plays, and a YM2148 has MIDI and the music keyboard (<see cref="MsxMusicKeyboard"/>). Its ROM's <c>CALL MUSIC</c>
///  turns the computer into a synthesizer.
/// </summary>
/// <remarks>
///  <para>
///   Designed from the unit's schematic and I/O map, from Yamaha's documentation. The ROM answers wherever its slot is
///   selected, but for the last 128 bytes of each 16K, of which <c>$3FF0</c> to <c>$3FF7</c> are the registers:
///   <c>$3FF0</c> and <c>$3FF1</c> the YM2151's address and data, whose status either reads, and the rest the YM2148's.
///   The unit has no A14 and A15, so all this repeats in every 16K, but that the SFG-05's program, 32K, takes A14.
///  </para>
///  <para>
///   A pair of flip-flops (IC113) holds the Z80's <c>WAIT</c> for a clock when it reaches a register, but not when it
///   reached one just before, as the second byte of <c>LD [$3FF0],HL</c> does. Either chip pulls
///   <c>INT</c>, and the YM2148 answers every interrupt's acknowledge, the video display processor's too, with a vector.
///  </para>
///  <para>
///   Some SFG-05s have a YM2164 in the YM2151's place, which isn't modeled, though Yamaha's schematic of it shows a
///   YM2151. In either unit the YM2151's CT1 pin turns on a filter for the right channel, which isn't modeled either.
///  </para>
/// </remarks>
public sealed class MsxFmUnit
{
    /// <summary>
    ///  The size of the SFG-01's ROM.
    /// </summary>
    public const int RomSize = 0x4000;

    /// <summary>
    ///  The size of the SFG-05's ROM.
    /// </summary>
    public const int LargeRomSize = 0x8000;

    // A character is ten bits, at 4 MHz / 128 = 31,250 a second.
    private const int ClocksPerCharacter = (int)(MsxTiming.ClockHertz * 10L / 31250);

    // The addresses that A7 to A13 being all 1 keep the ROM from, and the registers there.
    private const int NoRom = 0x3F80;
    private const int Registers = 0x3FF0;
    private const int RegisterMask = 0x3FF8;

    // The first two registers are the YM2151's.
    private const int SoundRegisters = 2;

    // Bounds the work of the next look at a silent sound chip.
    private const int MostOwed = 0x1_0000;

    private readonly byte[] _rom;
    private readonly Ym2151 _sound = new();
    private MsxBus? _board;
    private long _settledClock;

    // Whether MIDI passes, which runs on every clock.
    private bool _isMidiBusy;

    /// <summary>
    ///  Creates the unit.
    /// </summary>
    /// <param name="rom">
    ///  Its ROM, 16K or 32K, copied: MAME's <c>sfg01.rom</c>, or <c>sfg05a.rom</c>, which is the later program for
    ///  the same board.
    /// </param>
    /// <exception cref="ArgumentException">The ROM is another size.</exception>
    public MsxFmUnit(ReadOnlySpan<byte> rom)
    {
        if (rom.Length is not (RomSize or LargeRomSize))
        {
            throw new ArgumentException($"An FM unit's ROM is 16K or 32K, not {rom.Length} bytes.", nameof(rom));
        }

        _rom = rom.ToArray();
        MidiSender = new(Interface);
        Midi.Input = MidiSender;
        Interface.Transmitted = Midi.Send;
        MidiSender.Wake = Reschedule;
    }

    /// <summary>
    ///  Gets the sound chip as it is now. But for its sound and interrupt, get it again after the machine has run,
    ///  rather than keep it.
    /// </summary>
    public Ym2151 Sound
    {
        get
        {
            SettleAccess();
            return _sound;
        }
    }

    /// <summary>
    ///  Gets the chip with the MIDI port, the keyboard's lines and the vectors. Write to its registers through
    ///  <see cref="Write"/>, at their addresses, which wakes the unit.
    /// </summary>
    public Ym2148 Interface { get; } = new() { CyclesPerCharacter = ClocksPerCharacter };

    /// <summary>
    ///  Gets the music keyboard.
    /// </summary>
    public MsxMusicKeyboard Keyboard { get; } = new();

    /// <summary>
    ///  Gets the MIDI output, which the host sends to a file.
    /// </summary>
    public OutputDevice Midi { get; } =
        OutputDevice.SerialPort("midi", "MIDI ports", "MIDI OUT and IN, 31,250 baud", "YM2148");

    /// <summary>
    ///  Gets what is at MIDI IN, which sends the host's bytes. Unlike a real MIDI cable it waits until the program has
    ///  read the last one, so none is lost.
    /// </summary>
    public SerialSender MidiSender { get; }

    /// <summary>
    ///  Gets the ROM.
    /// </summary>
    public ReadOnlySpan<byte> Rom => _rom;

    /// <summary>
    ///  Gets whether the unit asks for an interrupt.
    /// </summary>
    public bool Interrupt => _sound.Interrupt || Interface.Interrupt;

    /// <summary>
    ///  Gets what an address in the unit's slot reaches.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The ROM, the registers, or nothing.</returns>
    public static MsxMemoryArea AreaAt(ushort address) => (address & RegisterMask) == Registers
        ? MsxMemoryArea.FmRegisters
        : (address & NoRom) == NoRom ? MsxMemoryArea.Empty : MsxMemoryArea.FmRom;

    /// <summary>
    ///  Reads an address in the unit's slot.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The byte.</returns>
    public byte Read(ushort address)
    {
        if (AreaAt(address) != MsxMemoryArea.FmRegisters) { return Peek(address); }
        Interface.KeyboardInput = Keyboard.Read(Interface.KeyboardSelect);
        int register = address & 7;
        return register < SoundRegisters ? Sound.ReadStatus() : Interface.Read(register);
    }

    /// <summary>
    ///  Reads an address in the unit's slot for a debugger, changing nothing.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The byte.</returns>
    public byte Peek(ushort address)
    {
        switch (AreaAt(address))
        {
            case MsxMemoryArea.FmRom:
                return _rom[address & (_rom.Length - 1)];
            case MsxMemoryArea.FmRegisters:
                Interface.KeyboardInput = Keyboard.Read(Interface.KeyboardSelect);
                int register = address & 7;
                return register < SoundRegisters ? Sound.ReadStatus() : Interface.Peek(register);
            default:
                return 0xFF;
        }
    }

    /// <summary>
    ///  Writes an address in the unit's slot.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="value">The byte.</param>
    public void Write(ushort address, byte value)
    {
        if (AreaAt(address) != MsxMemoryArea.FmRegisters) { return; }
        int register = address & 7;
        if (register < SoundRegisters)
        {
            Sound.Write(register, value);
        }
        else
        {
            SettleAccess();
            Interface.Write(register, value);
        }

        Schedule();
    }

    /// <summary>
    ///  Connects the board, whose clock the unit runs by and which wakes it.
    /// </summary>
    /// <param name="board">The board.</param>
    internal void AttachClock(MsxBus board)
    {
        _board = board;
        _settledClock = board.BoardClock;
        Schedule();
    }

    /// <summary>
    ///  Runs the unit's clocks up to one of the board's.
    /// </summary>
    /// <param name="clock">The board's clock.</param>
    internal void Settle(long clock)
    {
        int clocks = (int)(clock - _settledClock);

        // Less than none is for a callback that a sent character makes, before the board has counted the clock.
        if (clocks <= 0) { return; }
        _settledClock = clock;
        try
        {
            _sound.Advance(clocks);
            for (; _isMidiBusy && clocks > 0; clocks--)
            {
                Interface.Tick();
                MidiSender.Advance(1);
            }
        }
        finally
        {
            Schedule();
        }
    }

    private void SettleAccess()
    {
        if (_board is { } board) { Settle(board.BoardClock); }
    }

    private void Reschedule()
    {
        SettleAccess();
        Schedule();
    }

    private void Schedule()
    {
        _isMidiBusy = !Interface.IsIdle || !MidiSender.IsIdle;
        _board?.SetFmDeadline(_settledClock + (_isMidiBusy ? 1 : Math.Min(_sound.QuietClocks, MostOwed) + 1));
    }

    /// <summary>
    ///  Resets both chips.
    /// </summary>
    internal void Reset()
    {
        SettleAccess();
        _sound.Reset();
        Interface.Reset();
        Schedule();
    }
}
