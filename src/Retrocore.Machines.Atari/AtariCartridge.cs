// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Security.Cryptography;

namespace Retrocore.Machines.Atari;

/// <summary>
///  A ROM cartridge: a plain 8 KB or 16 KB one, or one that switches banks through the cartridge control page
///  (<c>$D500-$D5FF</c>), as <see cref="AtariCartridgeType"/> lists.
/// </summary>
/// <remarks>
///  <para>
///   A cartridge drives <c>RD4</c> to map itself at <c>$8000-$9FFF</c> and <c>RD5</c> at <c>$A000-$BFFF</c>, either
///   unmapping the RAM there; some turn <c>RD5</c> off from the control page to give the RAM back. The banking
///   follows MAME's <c>a800</c> cartridge devices. A write to ROM does nothing but switch Bounty
///   Bob's banks, as a read does.
///  </para>
///  <para>
///   Atarimax's and SIC!'s cartridges aren't ROM but flash memory, which a program erases and writes
///   (<see cref="AtariFlashChip"/>, and in the 256 KB SIC! <see cref="AtariPageFlashChip"/>, the chip of that size that
///   the Altirra Hardware Reference Manual, 8.4, lists for SIC!). What it wrote stays until the cartridge is loaded
///   again; the image isn't changed.
///  </para>
///  <para>
///   A SpartaDOS X cartridge has a slot of its own on top, and shows either its ROM or the cartridge plugged in there
///   (<see cref="Plugged"/>), which sees every access to the control page too.
///  </para>
/// </remarks>
public sealed class AtariCartridge
{
    // What bits 5 and 6 of the byte written to Corina choose for its window; 0 is the first half of its flash memory.
    private const int CorinaSecondHalf = 0x20;
    private const int CorinaEeprom = 0x40;

    // Its flash memory's half, or its RAM; and the images' sizes, each with 8 KB of EEPROM.
    private const int CorinaHalf = 0x80000;
    private const int CorinaRamSize = CorinaHalf + 0x2000;
    private const int CorinaSize = (2 * CorinaHalf) + 0x2000;

    private readonly byte[] _rom;
    private int _bank;

    // Bounty Bob's second bank, at $9000.
    private int _upperBank;

    // Corina's RAM and EEPROM, and the X2212's RAM and EEPROM in Telelink II.
    private readonly byte[] _ram;
    private readonly byte[] _eeprom;

    // The flash memory chips that a program can write, which share the ROM's bytes in order; none for most cartridges.
    private readonly IAtariFlashChip[] _flash;

    // The byte last written to SIC!'s control register, which reads back.
    private byte _sicControl;

    // What Corina's window shows: bits 5 and 6 of the byte written.
    private int _view;

    // The RD4 and RD5 lines as this cartridge itself drives them.
    private bool _rd4;
    private bool _rd5;

    /// <summary>
    ///  Constructs a cartridge from its ROM.
    /// </summary>
    /// <param name="rom">The ROM, in address and bank order.</param>
    /// <param name="type">The hardware; by default a plain cartridge of the ROM's size.</param>
    /// <param name="plugged">The cartridge in a SpartaDOS X cartridge's own slot, or null.</param>
    /// <exception cref="ArgumentException">
    ///  The ROM's size doesn't fit the type, or the cartridge has no slot for another, or not for that one.
    /// </exception>
    public AtariCartridge(ReadOnlySpan<byte> rom, AtariCartridgeType? type = null, AtariCartridge? plugged = null)
    {
        Type = type ?? (rom.Length == 0x4000 ? AtariCartridgeType.Standard16 : AtariCartridgeType.Standard8);
        if (rom.Length != ExpectedSize(Type))
        {
            throw new ArgumentException($"A {Type} cartridge is {ExpectedSize(Type)} bytes, not {rom.Length}.", nameof(rom));
        }

        if (plugged is not null && !HasSlot)
        {
            throw new ArgumentException("Only a SpartaDOS X cartridge has a slot for another.", nameof(plugged));
        }

        if (plugged?.IsRight == true)
        {
            throw new ArgumentException("A SpartaDOS X cartridge's slot takes a left cartridge.", nameof(plugged));
        }

        Plugged = plugged;
        _rom = rom.ToArray();
        _ram = Type switch
        {
            AtariCartridgeType.CorinaRam => new byte[CorinaHalf],
            AtariCartridgeType.Telelink2 => new byte[0x100],
            _ => []
        };

        // Corina's image ends with its EEPROM's contents. An erased X2212 holds ones, and Telelink II asks for new numbers.
        _eeprom = Type switch
        {
            _ when IsCorina => _rom[^0x2000..],
            AtariCartridgeType.Telelink2 => [.. Enumerable.Repeat((byte)0x0F, 0x100)],
            _ => []
        };

        _flash = Type switch
        {
            AtariCartridgeType.Atarimax128 or AtariCartridgeType.Sic128 or AtariCartridgeType.Sic512 =>
                [new AtariFlashChip(_rom)],
            AtariCartridgeType.Sic256 => [new AtariPageFlashChip(_rom)],
            _ when IsAtarimax1024 =>
                [new AtariFlashChip(_rom.AsMemory(0, 0x80000)), new AtariFlashChip(_rom.AsMemory(0x80000))],
            _ => []
        };

        Reset();
    }

    /// <summary>
    ///  Gets the hardware.
    /// </summary>
    public AtariCartridgeType Type { get; }

    /// <summary>
    ///  Gets the ROM, or the flash memory with what a program wrote to it.
    /// </summary>
    public ReadOnlySpan<byte> Rom => _rom;

    /// <summary>
    ///  Gets the ROM's size in bytes.
    /// </summary>
    public int Size => _rom.Length;

    /// <summary>
    ///  Gets whether the cartridge is in the right slot.
    /// </summary>
    public bool IsRight => Type == AtariCartridgeType.Right8;

    /// <summary>
    ///  Gets whether the cartridge has a slot of its own for another, as SpartaDOS X's do.
    /// </summary>
    public bool HasSlot => Type is AtariCartridgeType.SpartaDos64 or AtariCartridgeType.SpartaDos128;

    /// <summary>
    ///  Gets the cartridge plugged into this one's own slot, or null.
    /// </summary>
    public AtariCartridge? Plugged { get; }

    /// <summary>
    ///  Gets whether the cartridge shows <see cref="Plugged"/> in place of its own ROM.
    /// </summary>
    public bool ShowsPlugged { get; private set; }

    /// <summary>
    ///  Gets whether the cartridge maps itself, or the one plugged into it, at <c>$8000-$9FFF</c>.
    /// </summary>
    public bool Rd4 => ShowsPlugged ? Plugged?.Rd4 == true : _rd4;

    /// <summary>
    ///  Gets whether the cartridge maps itself, or the one plugged into it, at <c>$A000-$BFFF</c>.
    /// </summary>
    public bool Rd5 => ShowsPlugged ? Plugged?.Rd5 == true : _rd5;

    /// <summary>
    ///  Gets the bank switched in.
    /// </summary>
    public int Bank => _bank;

    /// <summary>
    ///  Reads a cartridge from a file: a <c>.car</c> with its 16-byte header, or a raw <c>.rom</c> or <c>.bin</c>, as
    ///  <see cref="Load(ReadOnlySpan{byte}, AtariCartridge?)"/> takes.
    /// </summary>
    /// <param name="path">The file.</param>
    /// <param name="plugged">The cartridge in a SpartaDOS X cartridge's own slot, or null.</param>
    /// <returns>The cartridge.</returns>
    public static AtariCartridge Load(string path, AtariCartridge? plugged = null) => Load(File.ReadAllBytes(path), plugged);

    /// <summary>
    ///  Reads a cartridge image: a <c>.car</c> with its 16-byte header, or a raw 8 KB or 16 KB ROM or Corina image, which
    ///  its size tells. Telelink II is known by its contents, as it is the only cartridge of its kind.
    /// </summary>
    /// <param name="data">The image.</param>
    /// <param name="plugged">The cartridge in a SpartaDOS X cartridge's own slot, or null.</param>
    /// <returns>The cartridge.</returns>
    /// <exception cref="NotSupportedException">The <c>.car</c> type isn't one this machine has.</exception>
    public static AtariCartridge Load(ReadOnlySpan<byte> data, AtariCartridge? plugged = null)
    {
        AtariCartridgeType? type = null;
        if (data.Length >= 16 && data[..4].SequenceEqual("CART"u8))
        {
            int number = BinaryPrimitives.ReadInt32BigEndian(data[4..]);
            type = (AtariCartridgeType)number;
            if (!Enum.IsDefined(type.Value))
            {
                throw new NotSupportedException($"Cartridge type {number} isn't supported.");
            }

            data = data[16..];
        }
        else if (data.Length is CorinaSize or CorinaRamSize)
        {
            type = data.Length == CorinaSize ? AtariCartridgeType.Corina : AtariCartridgeType.CorinaRam;
        }

        if (type is null or AtariCartridgeType.Standard8 && data.Length == 0x2000 && IsTelelink2(data))
        {
            type = AtariCartridgeType.Telelink2;
        }

        return new(data, type, plugged);
    }

    private static bool IsTelelink2(ReadOnlySpan<byte> rom) =>
        Convert.ToHexString(SHA256.HashData(rom)) == "FB6FE56EEDDE2D010A0422BB9325B4A2DAA389EEA68EE6114FA981DBCA11C1B6";

    /// <summary>
    ///  Returns the cartridge to its power-on bank.
    /// </summary>
    public void Reset()
    {
        Plugged?.Reset();
        ShowsPlugged = false;
        _view = 0;
        _ram.AsSpan().Fill(0xFF);

        _sicControl = 0;
        foreach (IAtariFlashChip chip in _flash) { chip.Reset(); }

        // SpartaDOS X powers on in bank 7, as MAME's does.
        _bank = Type switch
        {
            AtariCartridgeType.SpartaDos64 or AtariCartridgeType.SpartaDos128 => 7,
            AtariCartridgeType.OldAtarimax1024 => 0x7F,
            _ => 0
        };

        _upperBank = 0;
        _rd4 = IsXegs || IsMegaCart || IsCorina || Type is AtariCartridgeType.Standard16
            or AtariCartridgeType.Right8
            or AtariCartridgeType.Telelink2
            or AtariCartridgeType.Blizzard16
            or AtariCartridgeType.BountyBob;

        _rd5 = Type != AtariCartridgeType.Right8;
    }

    /// <summary>
    ///  Reads the cartridge as the CPU does: flash memory shows its status while it is written or erased.
    /// </summary>
    /// <param name="address">An address in <c>$8000-$BFFF</c> the cartridge maps.</param>
    /// <param name="cycle">The machine's cycle.</param>
    /// <returns>The byte.</returns>
    public byte Read(ushort address, long cycle)
    {
        if (ShowsPlugged) { return Plugged?.Read(address, cycle) ?? 0xFF; }
        return FlashAt(address, out int offset) is { } chip ? chip.Read(offset, cycle) : Read(address);
    }

    /// <summary>
    ///  Reads the cartridge's contents, with no side effects.
    /// </summary>
    /// <param name="address">An address in <c>$8000-$BFFF</c> the cartridge maps.</param>
    /// <returns>The byte.</returns>
    public byte Read(ushort address)
    {
        if (ShowsPlugged) { return Plugged?.Read(address) ?? 0xFF; }
        int offset = address & 0x1FFF;
        bool high = address >= 0xA000;
        return Type switch
        {
            AtariCartridgeType.Standard8 or AtariCartridgeType.Right8 => _rom[offset],
            AtariCartridgeType.Standard16 or AtariCartridgeType.Blizzard16 => _rom[address - 0x8000],
            AtariCartridgeType.Oss8 or AtariCartridgeType.Oss091 => (address & 0x1000) == 0
                ? _rom[(address & 0x0FFF) | (_bank << 12)]
                : _rom[address & 0x0FFF],
            AtariCartridgeType.Oss034 or AtariCartridgeType.Oss043 => ReadTwoChips(address),
            AtariCartridgeType.BountyBob when high => _rom[0x8000 + offset],
            AtariCartridgeType.BountyBob => (address & 0x1000) == 0
                ? _rom[(_bank << 12) | offset]
                : _rom[0x4000 | (_upperBank << 12) | (address & 0x0FFF)],
            AtariCartridgeType.Telelink2 when !high => ReadTelelinkRam(address),
            _ when IsCorina => ReadCorina(address & 0x3FFF),
            _ when IsSic || IsMegaCart => _rom[(_bank << 14) | (address & 0x3FFF)],
            _ when IsXegs => high ? _rom[_rom.Length - 0x2000 + offset] : _rom[(_bank << 13) + offset],
            _ => _rom[(_bank << 13) + offset]
        };
    }

    /// <summary>
    ///  Writes the cartridge's RAM, EEPROM or flash memory, if it has any at the address.
    /// </summary>
    /// <param name="address">An address in <c>$8000-$BFFF</c> the cartridge maps.</param>
    /// <param name="value">The value.</param>
    /// <param name="cycle">The machine's cycle, which times flash memory.</param>
    public void Write(ushort address, byte value, long cycle)
    {
        if (ShowsPlugged)
        {
            Plugged?.Write(address, value, cycle);
        }
        else if (Type == AtariCartridgeType.Telelink2)
        {
            if (address >> 12 == 9) { _ram[address & 0xFF] = (byte)(value & 0x0F); }
        }
        else if (IsCorina && _view == CorinaSecondHalf && _ram.Length != 0)
        {
            _ram[(_bank << 14) | (address & 0x3FFF)] = value;
        }
        else if (IsCorina && _view == CorinaEeprom)
        {
            _eeprom[address & 0x1FFF] = value;
        }
        else if ((!IsSic || (_sicControl & 0x80) != 0) && FlashAt(address, out int offset) is { } chip)
        {
            // SIC!'s control register protects its flash memory unless bit 7 is set.
            chip.Write(offset, value, cycle);
        }
    }

    // The flash memory chip at an address and the offset in it, or null.
    private IAtariFlashChip? FlashAt(ushort address, out int offset)
    {
        offset = 0;
        if (_flash.Length == 0) { return null; }
        offset = IsSic ? (_bank << 14) | (address & 0x3FFF) : (_bank << 13) | (address & 0x1FFF);
        int size = _rom.Length / _flash.Length;
        IAtariFlashChip chip = _flash[offset / size];
        offset %= size;
        return chip;
    }

    // Corina's window: the first 512 KB of its flash memory, the second or its RAM, its EEPROM twice, or nothing.
    private byte ReadCorina(int offset) => _view switch
    {
        0 => _rom[(_bank << 14) | offset],
        CorinaSecondHalf => _ram.Length != 0 ? _ram[(_bank << 14) | offset] : _rom[CorinaHalf | (_bank << 14) | offset],
        CorinaEeprom => _eeprom[offset & 0x1FFF],
        _ => 0xFF
    };

    // The X2212 is 256 by 4 bits; nothing drives the high four.
    private byte ReadTelelinkRam(ushort address) => address >> 12 == 9 ? (byte)(0xF0 | _ram[address & 0xFF]) : (byte)0xFF;

    /// <summary>
    ///  Notes an access to an address the cartridge maps, which switches Bounty Bob's banks.
    /// </summary>
    /// <param name="address">An address in <c>$8000-$BFFF</c>.</param>
    public void Access(ushort address)
    {
        if (ShowsPlugged)
        {
            Plugged?.Access(address);
            return;
        }

        if (Type != AtariCartridgeType.BountyBob || (address & 0x2FFF) is not (>= 0x0FF6 and <= 0x0FF9)) { return; }
        int bank = (address & 0x0FFF) - 0x0FF6;
        if ((address & 0x1000) == 0) { _bank = bank; } else { _upperBank = bank; }
    }

    // The 034M's and 043M's two chips: the control page's A0 to A2 choose which drive the bus at $A000, and two at once
    // AND. The two types have the same ROM but for the order of the middle 4 KB banks.
    private byte ReadTwoChips(ushort address)
    {
        int offset = address & 0x0FFF;
        if ((address & 0x1000) != 0) { return _rom[0x3000 | offset]; }
        bool swapped = Type == AtariCartridgeType.Oss034;
        byte first = _rom[offset];
        byte second = _rom[(swapped ? 0x2000 : 0x1000) | offset];
        byte third = _rom[(swapped ? 0x1000 : 0x2000) | offset];
        return _bank switch
        {
            0 => first,
            1 => (byte)(first & third),
            3 or 7 => third,
            4 => second,
            5 => (byte)(second & third),
            _ => 0xFF
        };
    }

    /// <summary>
    ///  Reads the cartridge control page, with no side effects. Only SIC!'s register drives the bus.
    /// </summary>
    /// <param name="address">The address, <c>$D500-$D5FF</c>.</param>
    /// <returns>The byte.</returns>
    public byte ReadControl(ushort address) => IsSic && (address & 0xFF) < 0x20
        ? _sicControl
        : Plugged?.ReadControl(address) ?? 0xFF;

    /// <summary>
    ///  An access to the cartridge control page, which switches banks.
    /// </summary>
    /// <param name="address">The address, <c>$D500-$D5FF</c>.</param>
    /// <param name="value">The value written, or null for a read.</param>
    /// <returns>Whether <see cref="Rd4"/> or <see cref="Rd5"/> changed.</returns>
    public bool Control(ushort address, byte? value)
    {
        bool rd4 = Rd4;
        bool rd5 = Rd5;
        int low = address & 0xFF;
        int banks = _rom.Length / 0x2000;
        Plugged?.Control(address, value);
        switch (Type)
        {
            case AtariCartridgeType.Williams32:
            case AtariCartridgeType.Williams64:
                Select((low & 0x08) == 0, low & 7 & (banks - 1));
                break;
            case AtariCartridgeType.Express64:
                if ((low & 0xF0) == 0x70) { Select((low & 0x08) == 0, (low ^ 7) & 7); }
                break;
            case AtariCartridgeType.Diamond64:
                if ((low & 0xF0) == 0xD0) { Select((low & 0x08) == 0, (low ^ 7) & 7); }
                break;
            case AtariCartridgeType.SpartaDos64:
                if ((low & 0xF0) == 0xE0) { SelectSpartaDos(low, (low ^ 7) & 7); }
                break;
            case AtariCartridgeType.SpartaDos128:
                if (low >= 0xE0) { SelectSpartaDos(low, ((low ^ 7) & 7) | ((low & 0x10) == 0 ? 8 : 0)); }
                break;
            case AtariCartridgeType.Turbosoft64:
            case AtariCartridgeType.Turbosoft128:
                Select((low & 0x10) == 0, low & (banks - 1));
                break;
            case AtariCartridgeType.Atrax128:
                if (value is byte atrax) { Select((atrax & 0x80) == 0, atrax & 0x0F); }
                break;
            case AtariCartridgeType.Phoenix8:
            case AtariCartridgeType.Blizzard16:
                _rd4 = false;
                _rd5 = false;
                break;
            case AtariCartridgeType.Ultracart32:
                // Off, the next access is to the first bank again.
                if (!_rd5) { Select(enabled: true, 0); }
                else { Select(_bank != banks - 1, _bank + 1); }
                break;
            case AtariCartridgeType.ADawliah32:
                _bank = (_bank + 1) & (banks - 1);
                break;
            case AtariCartridgeType.Corina:
            case AtariCartridgeType.CorinaRam:
                if (low == 0 && value is byte corina)
                {
                    _bank = corina & 0x1F;
                    _view = corina & 0x60;
                    _rd4 = _rd5 = (corina & 0x80) == 0;
                }

                break;
            case AtariCartridgeType.Telelink2:
                // A read of $D501 recalls the X2212's RAM from its EEPROM, and a write to $D502 stores it there.
                if (low == 1 && value is null) { _eeprom.CopyTo(_ram, 0); }
                else if (low == 2 && value is not null) { _ram.CopyTo(_eeprom, 0); }
                break;
            case AtariCartridgeType.Oss034:
            case AtariCartridgeType.Oss043:
                Select((low & 0x08) == 0, low & 7);
                break;
            case AtariCartridgeType.Sic128:
            case AtariCartridgeType.Sic256:
            case AtariCartridgeType.Sic512:
                if (low < 0x20 && value is byte sic)
                {
                    _sicControl = sic;
                    _bank = sic & ((_rom.Length >> 14) - 1);
                    _rd4 = (sic & 0x20) != 0;
                    _rd5 = (sic & 0x40) == 0;
                }

                break;
            case AtariCartridgeType.Atarimax128:
                if (low < 0x20) { Select(low < 0x10, low & 0x0F); }
                break;
            case AtariCartridgeType.OldAtarimax1024:
            case AtariCartridgeType.Atarimax1024:
                Select(low < 0x80, low & 0x7F);
                break;
            case AtariCartridgeType.Oss8:
                // ---- 0--x bank 1; ---- 1--1 bank 0; ---- 1--0 off.
                if ((low & 0x08) == 0)
                {
                    Select(enabled: true, 1);
                }
                else
                {
                    Select((low & 1) != 0, 0);
                }

                break;
            case AtariCartridgeType.Oss091:
                // ---- 0--0 bank 1; ---- 0--1 bank 3; ---- 1--1 bank 2; ---- 1--0 off.
                if ((low & 0x08) == 0)
                {
                    Select(enabled: true, 1 | ((low & 1) << 1));
                }
                else
                {
                    Select((low & 1) != 0, 2);
                }

                break;
            default:
                if (value is byte bank && (IsXegs || IsMegaCart))
                {
                    _bank = bank & ((IsMegaCart ? banks / 2 : banks) - 1);
                    if (IsSwitchable) { _rd4 = _rd5 = (bank & 0x80) == 0; }
                }

                break;
        }

        return rd4 != Rd4 || rd5 != Rd5;
    }

    private bool IsXegs => Type is AtariCartridgeType.Xegs32
        or AtariCartridgeType.Xegs64
        or AtariCartridgeType.Xegs128
        or AtariCartridgeType.Xegs256
        or AtariCartridgeType.Xegs512
        or AtariCartridgeType.Xegs1024
        or (>= AtariCartridgeType.SwitchableXegs32 and <= AtariCartridgeType.SwitchableXegs1024);

    private bool IsMegaCart => Type is >= AtariCartridgeType.MegaCart16 and <= AtariCartridgeType.MegaCart1024;

    // The MegaCart and the switchable XEGS boards, which the written byte's high bit turns off.
    private bool IsSwitchable => Type is >= AtariCartridgeType.MegaCart16 and <= AtariCartridgeType.SwitchableXegs1024;

    private bool IsCorina => Type is AtariCartridgeType.Corina or AtariCartridgeType.CorinaRam;

    private bool IsAtarimax1024 => Type is AtariCartridgeType.OldAtarimax1024 or AtariCartridgeType.Atarimax1024;

    private bool IsSic => Type is AtariCartridgeType.Sic128 or AtariCartridgeType.Sic256 or AtariCartridgeType.Sic512;

    private void Select(bool enabled, int bank)
    {
        _rd5 = enabled;
        if (enabled) { _bank = bank; }
    }

    // A3 clear chooses a bank; set, A2 chooses between the cartridge plugged in on top and nothing.
    private void SelectSpartaDos(int low, int bank)
    {
        Select((low & 0x08) == 0, bank);
        ShowsPlugged = (low & 0x0C) == 0x08;
    }

    private static int ExpectedSize(AtariCartridgeType type) => type switch
    {
        AtariCartridgeType.Corina => CorinaSize,
        AtariCartridgeType.CorinaRam => CorinaRamSize,
        >= AtariCartridgeType.MegaCart16 and <= AtariCartridgeType.MegaCart1024 =>
            0x4000 << (type - AtariCartridgeType.MegaCart16),
        >= AtariCartridgeType.SwitchableXegs32 and <= AtariCartridgeType.SwitchableXegs1024 =>
            0x8000 << (type - AtariCartridgeType.SwitchableXegs32),
        AtariCartridgeType.Standard8
            or AtariCartridgeType.Right8
            or AtariCartridgeType.Oss8
            or AtariCartridgeType.Phoenix8
            or AtariCartridgeType.Telelink2 => 0x2000,
        AtariCartridgeType.Standard16
            or AtariCartridgeType.Oss034
            or AtariCartridgeType.Oss043
            or AtariCartridgeType.Oss091
            or AtariCartridgeType.Blizzard16 => 0x4000,
        AtariCartridgeType.Williams32 or AtariCartridgeType.Xegs32 or AtariCartridgeType.Ultracart32 => 0x8000,
        AtariCartridgeType.ADawliah32 => 0x8000,
        AtariCartridgeType.BountyBob => 0xA000,
        AtariCartridgeType.SpartaDos64 or AtariCartridgeType.Turbosoft64 => 0x10000,
        AtariCartridgeType.Williams64 => 0x10000,
        AtariCartridgeType.Express64 => 0x10000,
        AtariCartridgeType.Diamond64 => 0x10000,
        AtariCartridgeType.Xegs64 => 0x10000,
        AtariCartridgeType.Xegs128 or AtariCartridgeType.Atarimax128 => 0x20000,
        AtariCartridgeType.SpartaDos128 or AtariCartridgeType.Turbosoft128 or AtariCartridgeType.Atrax128 => 0x20000,
        AtariCartridgeType.Sic128 => 0x20000,
        AtariCartridgeType.Xegs256 or AtariCartridgeType.Sic256 => 0x40000,
        AtariCartridgeType.Xegs512 or AtariCartridgeType.Sic512 => 0x80000,
        _ => 0x100000
    };
}
