// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Coleco;

/// <summary>
///  The ColecoVision's memory and I/O: OS7, 1K of RAM, the cartridge, the video display processor, the sound chip and
///  the two hand controllers.
/// </summary>
/// <remarks>
///  <para>
///   Memory: OS7 at <c>$0000</c>-<c>$1FFF</c>, the expansion port's space at <c>$2000</c>-<c>$5FFF</c> (reading 0, as
///   MAME's unmapped space does), the RAM at <c>$6000</c>-<c>$63FF</c> repeated to <c>$7FFF</c>, and the cartridge at
///   <c>$8000</c>-<c>$FFFF</c>.
///  </para>
///  <para>
///   Ports, decoded by A7-A5 and repeated through each block of 32: writes to <c>$80</c>-<c>$9F</c> select the
///   controllers' keypad halves, <c>$A0</c>-<c>$BF</c> are the video display processor (A0 clear its data port, set its
///   control port), writes to <c>$C0</c>-<c>$DF</c> select the joystick halves, writes to <c>$E0</c>-<c>$FF</c> go to
///   the sound chip and reads there are the controllers (A1 clear the first, set the second). Every other read is
///   <c>$FF</c>, as MAME's ColecoVision reads its unmapped ports, <c>$00</c>-<c>$7F</c> (the expansion port's)
///   among them.
///  </para>
/// </remarks>
public sealed class ColecoBus : IBus<ushort, byte>, IPortBus<ushort, byte>
{
    /// <summary>
    ///  The RAM's size.
    /// </summary>
    public const int RamSize = 0x400;

    private readonly byte[] _os7;
    private readonly byte[] _ram = new byte[RamSize];

    /// <summary>
    ///  Creates the bus.
    /// </summary>
    /// <param name="roms">The ROM.</param>
    /// <param name="video">The video display processor's model: the 9928A, or the 9929A for a PAL machine.</param>
    internal ColecoBus(ColecoRoms roms, Tms9918Model video)
    {
        _os7 = roms.Os7.ToArray();
        Video = new(video, ColecoTiming.VideoClocksPerCycle);
        Typing = new(Controller1);
    }

    /// <summary>
    ///  Gets the video display processor.
    /// </summary>
    public Tms9918 Video { get; }

    /// <summary>
    ///  Gets the sound.
    /// </summary>
    public ColecoAudio Audio { get; } = new();

    /// <summary>
    ///  Gets the first hand controller.
    /// </summary>
    public ColecoController Controller1 { get; } = new();

    /// <summary>
    ///  Gets the second hand controller.
    /// </summary>
    public ColecoController Controller2 { get; } = new();

    /// <summary>
    ///  Gets the keys typed on the first controller's keypad.
    /// </summary>
    public ColecoTyping Typing { get; }

    /// <summary>
    ///  Gets whether the controllers show their keypad halves, else their joystick halves; the keypad halves at
    ///  power-on, as in MAME.
    /// </summary>
    public bool KeypadMode { get; private set; } = true;

    /// <summary>
    ///  Gets or sets the cartridge in the slot, or null for none.
    /// </summary>
    public ColecoCartridge? Cartridge { get; set; }

    /// <inheritdoc/>
    public byte Read(ushort address) => Area(address) switch
    {
        ColecoMemoryArea.Rom => _os7[address],
        ColecoMemoryArea.Ram => _ram[address & (RamSize - 1)],
        ColecoMemoryArea.Cartridge => Cartridge?.Read(address - 0x8000) ?? 0xFF,
        _ => 0
    };

    /// <inheritdoc/>
    public void Write(ushort address, byte value)
    {
        if (Area(address) == ColecoMemoryArea.Ram) { _ram[address & (RamSize - 1)] = value; }
    }

    /// <summary>
    ///  Reads memory without side effects.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The byte.</returns>
    public byte Peek(ushort address) => Read(address);

    /// <summary>
    ///  Gets what an address reaches.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The area.</returns>
    public static ColecoMemoryArea Area(ushort address) => address switch
    {
        < 0x2000 => ColecoMemoryArea.Rom,
        < 0x6000 => ColecoMemoryArea.Expansion,
        < 0x8000 => ColecoMemoryArea.Ram,
        _ => ColecoMemoryArea.Cartridge
    };

    /// <inheritdoc/>
    public byte In(ushort port)
    {
        byte low = (byte)port;
        return (low & 0xE0) switch
        {
            0xA0 => (low & 1) == 0 ? Video.ReadData() : Video.ReadStatus(),
            0xE0 => ((low & 2) == 0 ? Controller1 : Controller2).Read(KeypadMode),
            _ => 0xFF
        };
    }

    /// <inheritdoc/>
    public void Out(ushort port, byte value)
    {
        byte low = (byte)port;
        switch (low & 0xE0)
        {
            case 0x80:
                KeypadMode = true;
                break;
            case 0xA0:
                if ((low & 1) == 0)
                {
                    Video.WriteData(value);
                }
                else
                {
                    Video.WriteControl(value);
                }

                break;
            case 0xC0:
                KeypadMode = false;
                break;
            case 0xE0:
                Audio.Chip.Write(value);
                break;
        }
    }

    /// <summary>
    ///  Runs one Z80 clock of the video display processor and the sound chip.
    /// </summary>
    internal void Tick()
    {
        Video.Run(ColecoTiming.VideoClocksPerCycle);
        Audio.Tick();
        if (Typing.IsActive) { Typing.Tick(); }
    }

    /// <summary>
    ///  Resets the video display processor; the RAM keeps what it holds.
    /// </summary>
    internal void Reset() => Video.Reset();
}
