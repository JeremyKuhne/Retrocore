// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;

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
///   among them, but for a Super Game Module's <c>$52</c>.
///  </para>
///  <para>
///   A Super Game Module in the expansion port takes writes to ports <c>$50</c>, <c>$51</c>, <c>$53</c> and
///   <c>$7F</c> and answers reads of <c>$52</c>, and its RAM, where enabled, covers OS7 and the console's RAM.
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
    private readonly ColecoCartridgeSlot _cartridgeSlot = new();
    private int _spinnerSample = ColecoTiming.SpinnerSampleCycles;

    /// <summary>
    ///  Creates the bus.
    /// </summary>
    /// <param name="roms">The ROM.</param>
    /// <param name="video">The video display processor's model: the 9928A, or the 9929A for a PAL machine.</param>
    /// <param name="superGameModule">Whether a Super Game Module is in the expansion port.</param>
    internal ColecoBus(ColecoRoms roms, Tms9918Model video, bool superGameModule = false)
    {
        _os7 = roms.Os7.ToArray();
        Video = new(video, ColecoTiming.VideoClocksPerCycle);
        Typing = new(Controller1);
        if (superGameModule)
        {
            SuperGameModule = new();
            Audio.Expansion = SuperGameModule.Chip;
        }
    }

    /// <summary>
    ///  Gets the Super Game Module in the expansion port, or null for none.
    /// </summary>
    public ColecoSuperGameModule? SuperGameModule { get; }

    /// <summary>
    ///  Gets the video display processor.
    /// </summary>
    public Tms9918 Video { get; }

    /// <summary>
    ///  Gets the OS7 ROM.
    /// </summary>
    public ReadOnlySpan<byte> Os7 => _os7;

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
    public ColecoCartridge? Cartridge
    {
        get => _cartridgeSlot.Current;
        set => _cartridgeSlot.SetDirect(value);
    }

    /// <summary>
    ///  Gets the ROM-only cartridge slot.
    /// </summary>
    public ICartridgeSlot<ColecoCartridge> CartridgeSlot => _cartridgeSlot;

    /// <summary>
    ///  Sets the cartridge a launch chose; a split-file image is launch-only.
    /// </summary>
    /// <param name="mount">The cartridge and its source.</param>
    /// <param name="launchOnly">Whether the launch combined several files.</param>
    public void MountCartridgeAtLaunch(CartridgeMount<ColecoCartridge> mount, bool launchOnly) =>
        _cartridgeSlot.MountAtLaunch(mount, launchOnly);

    /// <summary>
    ///  Sets a debugger-loaded cartridge overlay, distinct from an image.
    /// </summary>
    /// <param name="cartridge">The program's cartridge.</param>
    public void MountCartridgeOverlay(ColecoCartridge cartridge) => _cartridgeSlot.MountOverlay(cartridge);

    /// <inheritdoc/>
    public byte Read(ushort address) => AreaAt(address) switch
    {
        ColecoMemoryArea.Cartridge => Cartridge?.Read(address - 0x8000) ?? 0xFF,
        ColecoMemoryArea area => ReadBelowCartridge(area, address)
    };

    /// <inheritdoc/>
    public void Write(ushort address, byte value)
    {
        switch (AreaAt(address))
        {
            case ColecoMemoryArea.Ram:
                _ram[address & (RamSize - 1)] = value;
                break;
            case ColecoMemoryArea.ModuleRam when SuperGameModule is { } module:
                module.Write(address, value);
                break;
        }
    }

    /// <summary>
    ///  Reads memory without side effects: a bank-switching cartridge keeps its bank.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The byte.</returns>
    public byte Peek(ushort address) => AreaAt(address) switch
    {
        ColecoMemoryArea.Cartridge => Cartridge?.Peek(address - 0x8000) ?? 0xFF,
        ColecoMemoryArea area => ReadBelowCartridge(area, address)
    };

    /// <summary>
    ///  Gets what an address reaches now: the console's area, or the Super Game Module's RAM where it is enabled.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The area.</returns>
    public ColecoMemoryArea AreaAt(ushort address) =>
        SuperGameModule is { } module && module.Covers(address) ? ColecoMemoryArea.ModuleRam : Area(address);

    /// <summary>
    ///  Gets what an address reaches in the console's own map, without an expansion.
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

    // Everything but the cartridge, which reads without side effects.
    private byte ReadBelowCartridge(ColecoMemoryArea area, ushort address) => area switch
    {
        ColecoMemoryArea.Rom => _os7[address],
        ColecoMemoryArea.Ram => _ram[address & (RamSize - 1)],
        ColecoMemoryArea.ModuleRam when SuperGameModule is { } module => module.Read(address),
        _ => 0
    };

    /// <inheritdoc/>
    public byte In(ushort port)
    {
        byte low = (byte)port;
        return (low & 0xE0) switch
        {
            0xA0 => (low & 1) == 0 ? Video.ReadData() : Video.ReadStatus(),
            0xE0 => ((low & 2) == 0 ? Controller1 : Controller2).Read(KeypadMode),
            _ => SuperGameModule?.In(low) ?? 0xFF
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
            case < 0x80:
                SuperGameModule?.Out(low, value);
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
        if (Controller1.IsActive) { Controller1.Tick(); }
        if (Controller2.IsActive) { Controller2.Tick(); }
        if (--_spinnerSample == 0)
        {
            _spinnerSample = ColecoTiming.SpinnerSampleCycles;
            Controller1.Sample();
            Controller2.Sample();
        }
    }

    /// <summary>
    ///  Gets whether a spinner's pulse holds the Z80's INT.
    /// </summary>
    public bool InterruptRequest => Controller1.InterruptRequest || Controller2.InterruptRequest;

    /// <summary>
    ///  Resets the video display processor, the cartridge's bank and the Super Game Module; the RAM keeps what it holds.
    /// </summary>
    internal void Reset()
    {
        Video.Reset();
        Cartridge?.Reset();
        SuperGameModule?.Reset();
        _cartridgeSlot.AcknowledgeReset();
    }
}
