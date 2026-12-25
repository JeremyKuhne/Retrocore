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
///   A 128 has eight pages of RAM and two ROMs. Its bank register has the page at <c>$C000</c> in bits 0 to 2, the
///   page the ULA shows, 5 or 7, in bit 3 and the ROM in bit 4; bit 5 stops it changing until a reset clears it. It
///   answers ports with A1 and A15 clear, and it is clocked by reads too, which put in it what is on the bus. The sound
///   chip answers those with A1 clear and A15 set: with A14 set a write chooses a register and a read reads it, and
///   with A14 clear a write writes it (<i>Servicing Manual for Spectrum 128</i>, 4 and 5.6).
///  </para>
///  <para>
///   The manual has pages 4 to 7 as those the ULA shares (4.4). On the machine they are the odd ones
///   (<i>128K ZX Spectrum Technical Information</i>, comp.sys.sinclair FAQ).
///  </para>
///  <para>
///   The ULA answers every port whose address has A0 clear (5.4.2). Written: bits 0 to 2 are the border's colour, bit 3
///   the tape output and bit 4 the loudspeaker. Read: bits 0 to 4 are the keys of the half-rows that A8 to A15 select
///   and bit 6 the tape input (<i>ZX Spectrum BASIC Programming</i>, chapter 23); bits 5 and 7 are 1. A Kempston
///   interface answers instead where A5 to A7 are clear. A port nothing answers has what the ULA's reads leave on the
///   bus (<see cref="SpectrumUla.ReadFloatingBus"/>).
///  </para>
/// </remarks>
public sealed class SpectrumBus : IBus<ushort, byte>, IPortBus<ushort, byte>
{
    /// <summary>
    ///  The size of a page of memory.
    /// </summary>
    public const int PageSize = 0x4000;

    private const byte OpenBus = 0xFF;

    /// <summary>
    ///  What a 128's bank register has for 48K BASIC: page 0, the second ROM, and the lock.
    /// </summary>
    internal const byte BasicBank = SecondRom | Locked;

    // The bank register's bits.
    private const byte PageBits = 0x07;
    private const byte SecondScreen = 0x08;
    private const byte SecondRom = 0x10;
    private const byte Locked = 0x20;

    // The keys that joysticks press, for left, right, down, up and fire.
    private static readonly SpectrumKey[] s_firstSinclair =
        [SpectrumKey.D6, SpectrumKey.D7, SpectrumKey.D8, SpectrumKey.D9, SpectrumKey.D0];

    private static readonly SpectrumKey[] s_secondSinclair =
        [SpectrumKey.D1, SpectrumKey.D2, SpectrumKey.D3, SpectrumKey.D4, SpectrumKey.D5];

    private static readonly SpectrumKey[] s_cursor =
        [SpectrumKey.D5, SpectrumKey.D8, SpectrumKey.D6, SpectrumKey.D7, SpectrumKey.D0];

    // The ROM, and the RAM that the Z80 sees in each 16K of its space; null where there is none.
    private readonly byte[] _rom;
    private readonly byte[]? _rom1;
    private readonly byte[]?[] _pages = new byte[]?[8];
    private readonly byte[]?[] _map = new byte[]?[4];

    // Pages 5 and 7, those the ULA shows.
    private readonly byte[] _screen;
    private readonly byte[] _secondScreen;

    // The cartridge's ROM since the last reset, or null.
    private byte[]? _cartridge;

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
        Is128 = model >= SpectrumModel.Spectrum128;
        if (Is128 == roms.Rom1.IsEmpty)
        {
            throw new ArgumentException(Is128 ? "A Spectrum 128 has two ROMs." : "A 48K Spectrum has one ROM.", nameof(roms));
        }

        _rom = roms.Rom.ToArray();
        _rom1 = Is128 ? roms.Rom1.ToArray() : null;
        ReadOnlySpan<int> pages = model switch
        {
            SpectrumModel.Spectrum16K => [5],
            SpectrumModel.Spectrum48K => [5, 2, 0],
            _ => [0, 1, 2, 3, 4, 5, 6, 7]
        };

        foreach (int page in pages) { _pages[page] = new byte[PageSize]; }
        _screen = _pages[5] = new byte[PageSize];
        _secondScreen = _pages[7] ?? _screen;

        _map[0] = _rom;
        _map[1] = _screen;
        _map[2] = _pages[2];
        _map[3] = _pages[0];
        Ula = new(timing, _screen);
        Audio = new(timing, Is128);
        Typing = new(Keyboard, timing.CyclesPerFrame);
        Cassette = new(timing, () => !Is128 || (BankRegister & Locked) != 0);
        CassetteDrive = new(this);
    }

    /// <summary>
    ///  Gets whether the machine has a 128's pages of RAM, second ROM and sound chip.
    /// </summary>
    public bool Is128 { get; }

    /// <summary>
    ///  Gets a 128's bank register: the page at <c>$C000</c>, the one shown, the ROM and whether it is locked.
    /// </summary>
    public byte BankRegister { get; private set; }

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
    ///  Gets the ROM, or a 128's ROM 0.
    /// </summary>
    public ReadOnlySpan<byte> Rom => _rom;

    /// <summary>
    ///  Gets the ROM with 48K BASIC: a 128's ROM 1, or the only one.
    /// </summary>
    public ReadOnlySpan<byte> BasicRom => _rom1 ?? _rom;

    /// <summary>
    ///  Gets a page of RAM.
    /// </summary>
    /// <param name="number">The page, 0 to 7.</param>
    /// <returns>Its 16K, or nothing for one the machine hasn't.</returns>
    public Span<byte> Page(int number) => _pages[number];

    /// <summary>
    ///  Gets the page the ULA shows, 5 or a 128's 7.
    /// </summary>
    public int ShownPage => (BankRegister & SecondScreen) != 0 ? 7 : 5;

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
        if (address >= PageSize)
        {
            int number = address >= 0xC000 ? BankRegister & PageBits : 0;
            return number == 0 ? SpectrumMemoryArea.Ram : SpectrumMemoryArea.Page1 + (number - 1);
        }

        if (page == _rom) { return SpectrumMemoryArea.Rom; }
        return page == _rom1 ? SpectrumMemoryArea.Rom1 : SpectrumMemoryArea.Cartridge;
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
        byte value = Answer(port);
        if (IsBankPort(port)) { SetBank(value); }
        return value;
    }

    // What a port's read finds on the bus.
    private byte Answer(ushort port)
    {
        // A Kempston interface is there while A5 to A7 are 0 (comp.sys.sinclair FAQ, "Hardware Ports"), and wins over
        // the ULA (the same, "48K ZX Spectrum Technical Information").
        if (JoystickInterface == SpectrumJoystickInterface.Kempston && (port & 0xE0) == 0)
        {
            return (byte)_joysticks[0];
        }

        if ((port & 1) == 0)
        {
            UlaWasRead = true;
            return (byte)(0xA0 | Keyboard.Read((byte)(port >> 8)) | (TapeInput ? 0x40 : 0));
        }

        return Audio.Chip is { } chip && (port & 0xC002) == 0xC000 ? chip.Read() : Ula.ReadFloatingBus(IsShared(port));
    }

    private bool IsBankPort(ushort port) => Is128 && (port & 0x8002) == 0;

    /// <inheritdoc/>
    public void Out(ushort port, byte value)
    {
        if (IsBankPort(port)) { SetBank(value); }
        if (Audio.Chip is { } chip && (port & 0x8002) == 0x8000)
        {
            if ((port & 0x4000) != 0) { chip.LatchAddress(value); }
            else { chip.Write(value); }
        }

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
        _cartridge = CartridgeSlot.Cartridge?.Rom;
        CartridgeSlot.AcknowledgeReset();
        Map();
    }

    /// <summary>
    ///  Puts the ROM in the Z80's space, whatever cartridge is in.
    /// </summary>
    internal void MapRom()
    {
        _cartridge = null;
        Map();
    }

    /// <summary>
    ///  Resets what a 128's reset line reaches: the bank register and the sound chip.
    /// </summary>
    internal void Reset()
    {
        BankRegister = 0;
        Audio.Chip?.Reset();
        Map();
    }

    /// <summary>
    ///  Writes a 128's bank register, unless it is locked.
    /// </summary>
    /// <param name="value">The value.</param>
    internal void SetBank(byte value)
    {
        if ((BankRegister & Locked) != 0) { return; }
        BankRegister = (byte)(value & 0x3F);
        Map();
    }

    private void Map()
    {
        int page = BankRegister & PageBits;
        _map[0] = _cartridge ?? ((BankRegister & SecondRom) != 0 ? _rom1 : _rom);
        _map[3] = _pages[page];
        _shared[3] = (page & 1) != 0;
        Ula.Show((BankRegister & SecondScreen) != 0 ? _secondScreen : _screen);
    }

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
