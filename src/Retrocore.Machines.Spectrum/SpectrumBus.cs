// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Spectrum;

/// <summary>
///  The Spectrum's memory and I/O.
/// </summary>
/// <remarks>
///  <para>
///   The ROM is at <c>$0000</c>, the 16K of RAM that the ULA shares at <c>$4000</c>, and the 48K machine's other 32K at
///   <c>$8000</c> (<i>Servicing Manual for ZX Spectrum</i>, 4). The RAM is numbered here as the Spectrum 128 numbers
///   its pages, so the 48K machine has pages 5, 2 and 0.
///  </para>
///  <para>
///   The ULA answers every port whose address has A0 clear (5.4.2). Written: bits 0 to 2 are the border's colour, bit 3
///   the tape output and bit 4 the loudspeaker. Read: bits 0 to 4 are the keys of the half-rows that A8 to A15 select
///   and bit 6 the tape input (<i>ZX Spectrum BASIC Programming</i>, chapter 23); bits 5 and 7 are 1. A Kempston
///   interface answers reads of the ports with A5 to A7 clear, the ULA's too. A port nothing answers has what the
///   ULA's reads leave on the bus (<see cref="SpectrumUla.ReadFloatingBus"/>).
///  </para>
/// </remarks>
public sealed class SpectrumBus : IBus<ushort, byte>, IPortBus<ushort, byte>
{
    /// <summary>
    ///  The size of a page of memory.
    /// </summary>
    public const int PageSize = 0x4000;

    private const byte OpenBus = 0xFF;

    // The keys that joysticks press, for left, right, down, up and fire.
    private static readonly SpectrumKey[] s_firstSinclair =
        [SpectrumKey.D6, SpectrumKey.D7, SpectrumKey.D8, SpectrumKey.D9, SpectrumKey.D0];

    private static readonly SpectrumKey[] s_secondSinclair =
        [SpectrumKey.D1, SpectrumKey.D2, SpectrumKey.D3, SpectrumKey.D4, SpectrumKey.D5];

    private static readonly SpectrumKey[] s_cursor =
        [SpectrumKey.D5, SpectrumKey.D8, SpectrumKey.D6, SpectrumKey.D7, SpectrumKey.D0];

    // The ROM, and the RAM that the Z80 sees in each 16K of its space; null where there is none.
    private readonly byte[] _rom;
    private readonly byte[]?[] _pages = new byte[]?[8];
    private readonly byte[]?[] _map = new byte[]?[4];

    private readonly SpectrumJoystick[] _joysticks = new SpectrumJoystick[2];

    // Whether the ULA shares each of the four.
    private readonly bool[] _shared = [false, true, false, false];

    /// <summary>
    ///  Creates the bus.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="roms">The ROM.</param>
    /// <param name="timing">The timing.</param>
    internal SpectrumBus(SpectrumModel model, SpectrumRoms roms, SpectrumTiming timing)
    {
        _rom = roms.Rom.ToArray();
        byte[] shared = new byte[PageSize];
        _pages[5] = shared;
        if (model != SpectrumModel.Spectrum16K)
        {
            _pages[2] = new byte[PageSize];
            _pages[0] = new byte[PageSize];
        }

        _map[0] = _rom;
        _map[1] = shared;
        _map[2] = _pages[2];
        _map[3] = _pages[0];
        Ula = new(timing, shared);
        Audio = new(timing);
        Typing = new(Keyboard, timing.CyclesPerFrame);
        Cassette = new(timing, is48K: true);
        CassetteDrive = new(this);
    }

    /// <summary>
    ///  Gets the ULA's picture.
    /// </summary>
    public SpectrumUla Ula { get; }

    /// <summary>
    ///  Gets the sound.
    /// </summary>
    public SpectrumAudio Audio { get; }

    /// <summary>
    ///  Gets the cassette recorder.
    /// </summary>
    public SpectrumCassette Cassette { get; }

    /// <summary>
    ///  Gets the cassette recorder as a device.
    /// </summary>
    public SpectrumCassetteDrive CassetteDrive { get; }

    /// <summary>
    ///  Gets or sets whether the ULA's port has been read since this was cleared.
    /// </summary>
    internal bool UlaWasRead { get; set; }

    /// <summary>
    ///  Gets the keyboard.
    /// </summary>
    public SpectrumKeyboard Keyboard { get; } = new();

    /// <summary>
    ///  Gets the characters being typed on the keyboard.
    /// </summary>
    public SpectrumTyping Typing { get; }

    /// <summary>
    ///  Gets the ZX Interface 2's cartridge slot. A cartridge put in or taken out is there from the next reset.
    /// </summary>
    public CartridgeSlot<SpectrumCartridge> CartridgeSlot { get; } = new(
        CartridgeSlotIds.Cartridge,
        new DeviceInfo
        {
            Name = "Cartridge",
            Description = "ZX Interface 2 cartridge slot, 16K of ROM in place of the Spectrum's.",
            Controller = "ZX Interface 2",
            Formats = ["bin", "rom"]
        },
        CartridgeSlotCapabilities.Insert | CartridgeSlotCapabilities.Eject | CartridgeSlotCapabilities.ResetRequired);

    /// <summary>
    ///  Gets or sets what joins the joysticks.
    /// </summary>
    public SpectrumJoystickInterface JoystickInterface
    {
        get;
        set
        {
            SpectrumJoystick first = _joysticks[0];
            SpectrumJoystick second = _joysticks[1];
            SetJoystick(0, SpectrumJoystick.None);
            SetJoystick(1, SpectrumJoystick.None);
            field = value;
            SetJoystick(0, first);
            SetJoystick(1, second);
        }
    }

    /// <summary>
    ///  Gets the ROM.
    /// </summary>
    public ReadOnlySpan<byte> Rom => _rom;

    /// <summary>
    ///  Gets what was last written to the ULA's port.
    /// </summary>
    public byte UlaOutput { get; private set; }

    /// <summary>
    ///  Sets a joystick's switches.
    /// </summary>
    /// <param name="number">The joystick, 0 or 1; only a Sinclair interface has a second.</param>
    /// <param name="switches">The closed switches.</param>
    public void SetJoystick(int number, SpectrumJoystick switches)
    {
        SpectrumKey[] keys = (JoystickInterface, number) switch
        {
            (SpectrumJoystickInterface.Sinclair, 0) => s_firstSinclair,
            (SpectrumJoystickInterface.Sinclair, 1) => s_secondSinclair,
            (SpectrumJoystickInterface.Cursor, 0) => s_cursor,
            _ => []
        };

        Keyboard.SetJoystick(keys, _joysticks[number], switches);
        _joysticks[number] = switches;
    }

    /// <summary>
    ///  Gets a joystick's closed switches.
    /// </summary>
    /// <param name="number">The joystick, 0 or 1.</param>
    /// <returns>The switches.</returns>
    public SpectrumJoystick Joystick(int number) => _joysticks[number];

    /// <summary>
    ///  Gets what an address reaches.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The area.</returns>
    public SpectrumMemoryArea AreaAt(ushort address)
    {
        if (_map[address >> 14] is not { } page) { return SpectrumMemoryArea.Empty; }
        if (address >= PageSize) { return SpectrumMemoryArea.Ram; }
        return page == _rom ? SpectrumMemoryArea.Rom : SpectrumMemoryArea.Cartridge;
    }

    /// <summary>
    ///  Gets whether an address is in the RAM that the ULA shares.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>Whether it is.</returns>
    public bool IsShared(ushort address) => _shared[address >> 14];

    /// <inheritdoc/>
    public byte Read(ushort address) => _map[address >> 14]?[address & (PageSize - 1)] ?? OpenBus;

    /// <inheritdoc/>
    public void Write(ushort address, byte value)
    {
        if (address >= PageSize && _map[address >> 14] is { } page) { page[address & (PageSize - 1)] = value; }
    }

    /// <inheritdoc/>
    public byte In(ushort port)
    {
        // A Kempston interface is there while A5 to A7 are 0 (comp.sys.sinclair FAQ, "Hardware Ports"), and wins over
        // the ULA (the same, "48K ZX Spectrum Technical Information").
        if (JoystickInterface == SpectrumJoystickInterface.Kempston && (port & 0xE0) == 0)
        {
            return (byte)_joysticks[0];
        }

        if ((port & 1) != 0) { return Ula.ReadFloatingBus(IsShared(port)); }
        UlaWasRead = true;
        return (byte)(0xA0 | Keyboard.Read((byte)(port >> 8)) | (TapeInput ? 0x40 : 0));
    }

    /// <inheritdoc/>
    public void Out(ushort port, byte value)
    {
        if ((port & 1) != 0) { return; }
        UlaOutput = value;
        Ula.Border = (byte)(value & 7);
    }

    // The ULA's one pin for the tape and the loudspeaker, which with no tape reads as it is driven.
    private bool TapeInput => Cassette.IsMoving && Cassette.Mode == TapeMode.Playing
        ? Cassette.Input
        : (UlaOutput & 0x10) != 0;

    /// <summary>
    ///  Puts the cartridge, or without one the ROM, in the Z80's space.
    /// </summary>
    internal void MapCartridge()
    {
        _map[0] = CartridgeSlot.Cartridge?.Rom ?? _rom;
        CartridgeSlot.AcknowledgeReset();
    }

    /// <summary>
    ///  Puts the ROM in the Z80's space, whatever cartridge is in.
    /// </summary>
    internal void MapRom() => _map[0] = _rom;

    /// <summary>
    ///  Runs one T-state of everything but the Z80.
    /// </summary>
    internal void Tick()
    {
        Ula.Tick();
        Audio.Tick(UlaOutput);
        if (Cassette.Mode != TapeMode.Stopped) { Cassette.Tick((UlaOutput & 0x08) != 0); }
        if (Typing.IsActive) { Typing.Tick(); }
    }
}
