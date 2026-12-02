// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Numerics;

namespace Retrocore.Machines.Commodore.C64;

/// <summary>
///  A cartridge in the 64's expansion port: its ROML and ROMH chips, in banks of 8K, its EXROM and GAME lines, and the
///  bank switching its type does through I/O 1 (<c>$DE00-$DEFF</c>).
/// </summary>
/// <remarks>
///  <para>
///   EXROM and GAME are kept as their levels, true for high: an 8K cartridge holds EXROM low, a 16K one both, an
///   Ultimax one GAME alone. The PLA (<see cref="C64Pla"/>) maps ROML and ROMH by them. Bank 0 shows after a reset.
///  </para>
///  <para>
///   The bank-switching types follow the descriptions of VICE's <c>.crt</c> format and the cartridges' own
///   documentation (<see cref="C64CartridgeType"/>); no VICE or MAME code is used. An address with no chip in the
///   current bank reads as open bus.
///  </para>
/// </remarks>
internal sealed class C64Cartridge
{
    private const int BankSize = 0x2000;
    private static ReadOnlySpan<byte> CrtSignature => "C64 CARTRIDGE   "u8;
    private static ReadOnlySpan<byte> ChipSignature => "CHIP"u8;

    private readonly byte[]?[] _romL;
    private readonly byte[]?[] _romH;
    private readonly bool _exromAtReset;
    private readonly bool _gameAtReset;

    // Where an Ocean cartridge's second chip, which loads at $A000 in a .crt, starts in its run of banks; 0 for none.
    private readonly int _secondChip;

    // The RAM an Action Replay (8K) or an EasyFlash (256 bytes) has, or null.
    private readonly byte[]? _ram;
    private int _bank;

    // An Action Replay's state: its control register disabled until a reset or a freeze, and RAM in ROML's place. A
    // Final Cartridge III's register hidden until a reset or a freeze.
    private bool _disabled;
    private bool _ramEnabled;

    /// <summary>
    ///  Builds a cartridge from its banks.
    /// </summary>
    /// <param name="type">Its hardware.</param>
    /// <param name="exrom">EXROM's level after a reset, true for high.</param>
    /// <param name="game">GAME's level after a reset, true for high.</param>
    /// <param name="romL">ROML's 8K banks, by number; a missing one reads as open bus.</param>
    /// <param name="romH">ROMH's 8K banks, by number.</param>
    /// <param name="name">Its name.</param>
    /// <exception cref="ArgumentException">
    ///  The type is not one the 64 runs, a bank is not 8K, or the cartridge has no ROM.
    /// </exception>
    public C64Cartridge(
        C64CartridgeType type,
        bool exrom,
        bool game,
        IReadOnlyList<byte[]?> romL,
        IReadOnlyList<byte[]?> romH,
        string name = "")
    {
        ArgumentNullException.ThrowIfNull(romL);
        ArgumentNullException.ThrowIfNull(romH);
        if (!Enum.IsDefined(type))
        {
            throw new ArgumentException($"Cartridge hardware type {(int)type} is not one the 64 runs.", nameof(type));
        }

        if (romL.Concat(romH).Any(bank => bank is not null && bank.Length != BankSize))
        {
            throw new ArgumentException("Each bank is 8K.", nameof(romL));
        }

        if (romL.Concat(romH).All(bank => bank is null))
        {
            throw new ArgumentException("The cartridge has no ROM.", nameof(romL));
        }

        Type = type;
        Name = name;
        if (type == C64CartridgeType.Ocean && romH.Any(bank => bank is not null))
        {
            // Ocean's banks are one run, up to 64, that ROML and ROMH both read: a 256K cartridge's second chip is
            // banks 16-31, chosen with bit 4, and in 16K mode shows the same bank at $8000 and $A000. The second chip
            // follows the first at the next power of two of its banks.
            List<byte[]?> run = [.. romL];
            int second = (int)BitOperations.RoundUpToPowerOf2((uint)Math.Max(1, romL.Count));
            while (run.Count < second)
            {
                run.Add(item: null);
            }

            run.AddRange(romH);
            romL = run;
            romH = run;
            _secondChip = second;
        }

        _romL = [.. romL];
        _romH = type == C64CartridgeType.Ocean ? _romL : [.. romH];
        _exromAtReset = exrom;
        _gameAtReset = game;
        _ram = type switch
        {
            C64CartridgeType.ActionReplay => new byte[BankSize],
            C64CartridgeType.EasyFlash => new byte[0x100],
            _ => null
        };

        Reset();
    }

    /// <summary>
    ///  Gets the cartridge's hardware.
    /// </summary>
    public C64CartridgeType Type { get; }

    /// <summary>
    ///  Gets its name, from its <c>.crt</c> header or its files.
    /// </summary>
    public string Name { get; }

    /// <summary>
    ///  Gets the bank it shows.
    /// </summary>
    public int Bank => _bank;

    /// <summary>
    ///  Gets EXROM's level, true for high.
    /// </summary>
    public bool ExRom { get; private set; }

    /// <summary>
    ///  Gets GAME's level, true for high.
    /// </summary>
    public bool Game { get; private set; }

    /// <summary>
    ///  Gets whether the cartridge pulls NMI: a freezer after its button is pressed, until its code lets it go.
    /// </summary>
    public bool Nmi { get; private set; }

    /// <summary>
    ///  Gets whether the cartridge has a freeze button: the Action Replay and the Final Cartridges.
    /// </summary>
    public bool CanFreeze => Type is C64CartridgeType.ActionReplay
        or C64CartridgeType.FinalCartridge
        or C64CartridgeType.FinalCartridgeIII;

    /// <summary>
    ///  Gets the PLA's GAME and EXROM inputs as the cartridge drives them.
    /// </summary>
    public int Lines => (Game ? C64Pla.Game : 0) | (ExRom ? C64Pla.ExRom : 0);

    /// <summary>
    ///  Shows bank 0 with the lines as they come up, as the RESET line does.
    /// </summary>
    public void Reset()
    {
        _bank = 0;
        _disabled = false;
        _ramEnabled = false;
        Nmi = false;
        FreezePending = false;
        (ExRom, Game) = Type switch
        {
            // The control register's reset value, 0: GAME high and EXROM low, 8K at $8000 with the cartridge's start.
            C64CartridgeType.ActionReplay => (false, true),

            // 16K, with the start in ROML.
            C64CartridgeType.FinalCartridge or C64CartridgeType.FinalCartridgeIII => (false, false),

            // $DE02 at 0 lets the boot jumper hold GAME low, with EXROM high: Ultimax, from ROMH's bank 0.
            C64CartridgeType.EasyFlash => (true, false),
            _ => (_exromAtReset, _gameAtReset)
        };
    }

    /// <summary>
    ///  Gets whether the freeze button has pulled NMI and the cartridge waits for the processor to fetch the NMI
    ///  vector, when it maps itself in (<see cref="EnterFreeze"/>).
    /// </summary>
    public bool FreezePending { get; private set; }

    /// <summary>
    ///  Presses the freeze button: the cartridge pulls NMI, and maps itself in Ultimax once the processor takes the
    ///  interrupt, as the board does on seeing it, not before, so the program it interrupts finishes its instruction
    ///  and pushes its state with the memory as it was. An Action Replay's register comes back as a reset leaves it,
    ///  enabled, at bank 0, without RAM.
    /// </summary>
    /// <returns>Whether the cartridge has the button.</returns>
    public bool Freeze()
    {
        if (!CanFreeze)
        {
            return false;
        }

        if (Type == C64CartridgeType.ActionReplay)
        {
            _bank = 0;
            _ramEnabled = false;
        }

        _disabled = false;
        Nmi = true;
        FreezePending = true;
        return true;
    }

    /// <summary>
    ///  Maps the cartridge in Ultimax for a freeze, as the processor fetches the NMI vector at <c>$FFFA</c>, which is
    ///  then the cartridge's own.
    /// </summary>
    public void EnterFreeze()
    {
        FreezePending = false;
        ExRom = true;
        Game = false;
    }

    /// <summary>
    ///  Reads ROML, at <c>$8000-$9FFF</c>.
    /// </summary>
    /// <param name="address">The address; its low 13 bits choose the byte.</param>
    /// <returns>The byte, or null where no chip answers.</returns>
    public byte? ReadRomL(int address)
    {
        if (_ramEnabled && _ram is not null)
        {
            return _ram[address & (BankSize - 1)];
        }

        return Chip(_romL, _bank) is { } bank ? bank[address & (BankSize - 1)] : null;
    }

    /// <summary>
    ///  Writes ROML or ROMH, as the processor can only in Ultimax: an Action Replay's RAM takes it, where enabled.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="value">The byte.</param>
    public void WriteRom(int address, byte value)
    {
        if (_ramEnabled && _ram is not null && address is >= 0x8000 and < 0xA000)
        {
            _ram[address & (BankSize - 1)] = value;
        }
    }

    /// <summary>
    ///  Reads ROMH, at <c>$A000-$BFFF</c>, or <c>$E000-$FFFF</c> in Ultimax.
    /// </summary>
    /// <param name="address">The address; its low 13 bits choose the byte.</param>
    /// <returns>The byte, or null where no chip answers.</returns>
    /// <remarks>
    ///  <para>
    ///   An Action Replay has one ROM, so ROMH shows ROML's bank, as in Ultimax after a freeze.
    ///  </para>
    /// </remarks>
    public byte? ReadRomH(int address)
    {
        byte[]?[] banks = Type == C64CartridgeType.ActionReplay ? _romL : _romH;
        return Chip(banks, _bank) is { } bank ? bank[address & (BankSize - 1)] : null;
    }

    /// <summary>
    ///  Reads I/O 1, <c>$DE00-$DEFF</c>: Dinamic's cartridges switch banks by it, a Final Cartridge switches off, and
    ///  the Final Cartridges answer with ROML's <c>$1E00</c> page.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="sideEffects">
    ///  Whether the read is the processor's, which can switch banks, or a debugger's peek.
    /// </param>
    /// <returns>The byte, or null where the cartridge leaves the data lines alone and the read sees open bus.</returns>
    public byte? ReadIo1(int address, bool sideEffects)
    {
        switch (Type)
        {
            case C64CartridgeType.Dinamic:
                if (sideEffects)
                {
                    _bank = address & 0x0F;
                }

                return null;
            case C64CartridgeType.FinalCartridge:
                byte? page = RomPage(0x1E00, address);
                if (sideEffects)
                {
                    SwitchFinalCartridge(on: false);
                }

                return page;
            case C64CartridgeType.FinalCartridgeIII:
                return RomPage(0x1E00, address);
            default:
                return null;
        }
    }

    /// <summary>
    ///  Reads I/O 2, <c>$DF00-$DFFF</c>: an Action Replay's ROML or RAM's last page, a Final Cartridge's ROML
    ///  <c>$1F00</c> page (switching it on), and an EasyFlash's RAM.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="sideEffects">Whether the read is the processor's, or a debugger's peek.</param>
    /// <returns>The byte, or null where the cartridge leaves the data lines alone.</returns>
    public byte? ReadIo2(int address, bool sideEffects)
    {
        switch (Type)
        {
            case C64CartridgeType.ActionReplay:
                return _disabled ? null : ReadRomL(0x1F00 | (address & 0xFF));
            case C64CartridgeType.FinalCartridge:
                byte? page = RomPage(0x1F00, address);
                if (sideEffects)
                {
                    SwitchFinalCartridge(on: true);
                }

                return page;
            case C64CartridgeType.FinalCartridgeIII:
                return RomPage(0x1F00, address);
            case C64CartridgeType.EasyFlash:
                return _ram?[address & 0xFF];
            default:
                return null;
        }
    }

    /// <summary>
    ///  Writes I/O 2, <c>$DF00-$DFFF</c>: an Action Replay's RAM where enabled, a Final Cartridge switching on, a
    ///  Final Cartridge III's register at <c>$DFFF</c>, and an EasyFlash's RAM.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="value">The byte.</param>
    public void WriteIo2(int address, byte value)
    {
        switch (Type)
        {
            case C64CartridgeType.ActionReplay when _ramEnabled && !_disabled && _ram is not null:
                _ram[0x1F00 | (address & 0xFF)] = value;
                break;
            case C64CartridgeType.FinalCartridge:
                SwitchFinalCartridge(on: true);
                break;
            case C64CartridgeType.FinalCartridgeIII when (address & 0xFF) == 0xFF && !_disabled:
                // The bank, EXROM and GAME as levels, NMI pulled while bit 6 is low, and bit 7 hiding the register.
                _bank = value & 0x03;
                ExRom = (value & 0x10) != 0;
                Game = (value & 0x20) != 0;
                Nmi = (value & 0x40) == 0;
                _disabled = (value & 0x80) != 0;
                break;
            case C64CartridgeType.EasyFlash when _ram is not null:
                _ram[address & 0xFF] = value;
                break;
        }
    }

    // A page of ROML in the current bank, which the Final Cartridges show at I/O 1 and I/O 2.
    private byte? RomPage(int page, int address) =>
        Chip(_romL, _bank) is { } bank ? bank[page | (address & 0xFF)] : null;

    // A Final Cartridge in 16K, or out of the map, and a freeze's NMI let go.
    private void SwitchFinalCartridge(bool on)
    {
        ExRom = !on;
        Game = !on;
        Nmi = false;
    }

    /// <summary>
    ///  Writes I/O 1, <c>$DE00-$DEFF</c>, where the bank-switching types take their bank.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="value">The byte.</param>
    public void WriteIo1(int address, byte value)
    {
        switch (Type)
        {
            case C64CartridgeType.Ocean:
                _bank = value & 0x3F;
                break;
            case C64CartridgeType.MagicDesk:
                // Bit 7 lets EXROM go high, which takes the cartridge out of the map.
                _bank = value & 0x7F;
                ExRom = (value & 0x80) != 0 || _exromAtReset;
                break;
            case C64CartridgeType.FunPlay:
                _bank = ((value >> 3) & 0x07) | ((value & 0x01) << 3);
                if ((value & 0xC6) == 0x86)
                {
                    ExRom = true;
                    Game = true;
                }
                else if ((value & 0xC6) == 0x00)
                {
                    ExRom = _exromAtReset;
                    Game = _gameAtReset;
                }

                break;
            case C64CartridgeType.System3:
                _bank = address & 0x3F;
                break;
            case C64CartridgeType.ActionReplay when !_disabled:
                // GAME low for bit 0, EXROM high for bit 1, the bank in bits 3 and 4, RAM in ROML for bit 5; bit 6 ends
                // a freeze, letting NMI go, and bit 2 takes the cartridge out until a reset or a freeze.
                Game = (value & 0x01) == 0;
                ExRom = (value & 0x02) != 0;
                _bank = (value >> 3) & 0x03;
                _ramEnabled = (value & 0x20) != 0;
                if ((value & 0x40) != 0)
                {
                    Nmi = false;
                }

                if ((value & 0x04) != 0)
                {
                    _disabled = true;
                    _ramEnabled = false;
                    ExRom = true;
                    Game = true;
                }

                break;
            case C64CartridgeType.FinalCartridge:
                SwitchFinalCartridge(on: false);
                break;
            case C64CartridgeType.EasyFlash:
                // Only address bit 1 is decoded: $DE00 is the bank, $DE02 the control register, each mirrored.
                if ((address & 0x02) == 0)
                {
                    _bank = value & 0x3F;
                }
                else
                {
                    // $DE02: bit 1 set pulls EXROM low; bit 2 set lets bit 0 set pull GAME low, and with bit 2 clear
                    // the boot jumper, assumed fitted, holds GAME low.
                    Game = (value & 0x04) != 0 && (value & 0x01) == 0;
                    ExRom = (value & 0x02) == 0;
                }

                break;
        }
    }

    /// <summary>
    ///  Reads a cartridge from a file: a VICE <c>.crt</c> by its signature, or else a raw ROM, 8K at <c>$8000</c>, 16K
    ///  at <c>$8000-$BFFF</c>, or 4K or 8K in Ultimax by <paramref name="ultimax"/>.
    /// </summary>
    /// <param name="data">The file's bytes.</param>
    /// <param name="name">Its name, for a raw ROM; a <c>.crt</c> carries its own.</param>
    /// <param name="ultimax">Whether a raw 4K or 8K ROM is an Ultimax one's ROMH; a 16K one never is.</param>
    /// <returns>The cartridge.</returns>
    /// <exception cref="InvalidDataException">The file is not a cartridge this reads.</exception>
    public static C64Cartridge Load(byte[] data, string name = "", bool ultimax = false)
    {
        ArgumentNullException.ThrowIfNull(data);
        if (data.AsSpan().StartsWith(CrtSignature))
        {
            return ReadCrt(data);
        }

        try
        {
            return data.Length switch
            {
                0x1000 or BankSize when ultimax => new(
                    C64CartridgeType.Normal, exrom: true, game: false, [], [Mirror(data)], name),
                BankSize => new(C64CartridgeType.Normal, exrom: false, game: true, [data], [], name),
                0x4000 => new(
                    C64CartridgeType.Normal,
                    exrom: false,
                    game: false,
                    [data[..BankSize]],
                    [data[BankSize..]],
                    name),
                _ => throw new InvalidDataException(
                    $"A raw cartridge is 8K or 16K, or 4K or 8K for Ultimax; this one is {data.Length} bytes.")
            };
        }
        catch (ArgumentException e)
        {
            throw new InvalidDataException(e.Message, e);
        }
    }

    /// <summary>
    ///  Builds a cartridge from its chips' images, as MAME's software lists hold them: each area's ROM in one run.
    /// </summary>
    /// <param name="type">Its hardware.</param>
    /// <param name="exrom">EXROM's level after a reset, true for high.</param>
    /// <param name="game">GAME's level after a reset, true for high.</param>
    /// <param name="romL">
    ///  ROML's image, cut into 8K banks; a normal 16K cartridge's image with no ROMH image, and the Final Cartridges'
    ///  images, are 16K banks of ROML then ROMH.
    /// </param>
    /// <param name="romH">ROMH's image, cut into 8K banks, a 4K one mirrored.</param>
    /// <param name="name">Its name.</param>
    /// <returns>The cartridge.</returns>
    /// <exception cref="InvalidDataException">A chip is smaller than a bank and does not divide it.</exception>
    /// <exception cref="ArgumentException">The cartridge has no ROM.</exception>
    public static C64Cartridge FromImages(
        C64CartridgeType type,
        bool exrom,
        bool game,
        byte[]? romL,
        byte[]? romH,
        string name = "")
    {
        List<byte[]?> low = Banks(romL);
        List<byte[]?> high = Banks(romH);

        // A normal 16K cartridge in one image is ROML then ROMH, and the Final Cartridges' images are 16K banks of
        // ROML then ROMH each.
        bool sixteen = type is C64CartridgeType.FinalCartridge or C64CartridgeType.FinalCartridgeIII
            || (type == C64CartridgeType.Normal && low.Count == 2 && !game);

        if (sixteen && high.Count == 0)
        {
            high = [.. low.Where((_, index) => index % 2 == 1)];
            low = [.. low.Where((_, index) => index % 2 == 0)];
        }

        return new(type, exrom, game, low, high, name);

        static List<byte[]?> Banks(byte[]? image)
        {
            if (image is null || image.Length == 0)
            {
                return [];
            }

            if (image.Length < BankSize)
            {
                return [Mirror(image)];
            }

            return [.. image.Chunk(BankSize).Select(bank => bank.Length == BankSize ? bank : Mirror(bank))];
        }
    }

    // A chip smaller than a bank shows again through the rest of it.
    private static byte[] Mirror(byte[] chip)
    {
        if (chip.Length == BankSize)
        {
            return chip;
        }

        if (chip.Length == 0 || BankSize % chip.Length != 0)
        {
            throw new InvalidDataException($"A {chip.Length}-byte chip does not divide an 8K bank.");
        }

        byte[] bank = new byte[BankSize];
        for (int offset = 0; offset < BankSize; offset += chip.Length)
        {
            chip.CopyTo(bank, offset);
        }

        return bank;
    }

    // A bank number's lines past the cartridge's go nowhere, so it wraps at the next power of two of its banks; a
    // bank a dump leaves out, inside that, reads as open bus.
    private static byte[]? Chip(byte[]?[] banks, int bank)
    {
        if (banks.Length == 0)
        {
            return null;
        }

        int index = bank & ((int)BitOperations.RoundUpToPowerOf2((uint)banks.Length) - 1);
        return index < banks.Length ? banks[index] : null;
    }

    // VICE's CRT: a header (its length at $10, the hardware type at $16, EXROM and GAME at $18 and $19, the name at
    // $20), then CHIP packets: their length at 4, the chip's type at 8 (0 ROM), its bank at 10, its load address at 12
    // and its size at 14, then the bytes; all big-endian.
    private static C64Cartridge ReadCrt(ReadOnlySpan<byte> data)
    {
        if (data.Length < 0x40)
        {
            throw new InvalidDataException("The .crt file ends inside its header.");
        }

        int headerLength = BinaryPrimitives.ReadInt32BigEndian(data[0x10..]);
        ushort hardware = BinaryPrimitives.ReadUInt16BigEndian(data[0x16..]);
        C64CartridgeType type = (C64CartridgeType)hardware;
        if (!Enum.IsDefined(type))
        {
            throw new InvalidDataException($"The .crt file is hardware type {hardware}, which the 64 does not run.");
        }

        bool exrom = data[0x18] != 0;
        bool game = data[0x19] != 0;
        string name = System.Text.Encoding.ASCII.GetString(data.Slice(0x20, 0x20)).TrimEnd('\0', ' ');
        // Some files give the header as $20 bytes long, though it is $40, as other readers allow; a length read as
        // negative is taken as $40 too.
        headerLength = Math.Max(headerLength, 0x40);
        if (headerLength > data.Length)
        {
            throw new InvalidDataException("The .crt file's header length is wrong.");
        }

        List<byte[]?> low = [];
        List<byte[]?> high = [];
        int offset = headerLength;
        while (offset < data.Length)
        {
            if (data.Length - offset < 0x10 || !data[offset..].StartsWith(ChipSignature))
            {
                throw new InvalidDataException($"The .crt file has no CHIP packet at {offset}.");
            }

            int length = BinaryPrimitives.ReadInt32BigEndian(data[(offset + 4)..]);
            ushort chipType = BinaryPrimitives.ReadUInt16BigEndian(data[(offset + 8)..]);
            int bank = BinaryPrimitives.ReadUInt16BigEndian(data[(offset + 10)..]);
            int address = BinaryPrimitives.ReadUInt16BigEndian(data[(offset + 12)..]);
            int size = BinaryPrimitives.ReadUInt16BigEndian(data[(offset + 14)..]);
            if (length < 0x10 + size || length > data.Length - offset)
            {
                throw new InvalidDataException($"The .crt file's CHIP packet at {offset} runs past its end.");
            }

            if (chipType == 1)
            {
                throw new InvalidDataException("The .crt file has RAM, which no cartridge type here has.");
            }

            // Type 2 is flash, whose image is its contents at power-on, read here as ROM.
            if (chipType > 2)
            {
                throw new InvalidDataException($"The .crt file has a chip of type {chipType}, which is no ROM.");
            }

            byte[] bytes = data.Slice(offset + 0x10, size).ToArray();
            switch (address, size)
            {
                case (0x8000, 0x4000) when type == C64CartridgeType.Ocean:
                    throw new InvalidDataException(
                        "The .crt file has a 16K chip in an Ocean cartridge, whose chips are 8K.");

                case (0x8000, 0x4000):
                    Put(low, bank, bytes[..BankSize]);
                    Put(high, bank, bytes[BankSize..]);
                    break;
                case (0x8000, _):
                    Put(low, bank, Mirror(bytes));
                    break;
                case (0xA000 or 0xE000, _):
                    Put(high, bank, Mirror(bytes));
                    break;
                case (0xF000, 0x1000):
                    Put(high, bank, Mirror(bytes));
                    break;
                default:
                    throw new InvalidDataException(
                        $"The .crt file has a {size}-byte chip at ${address:X4}, where no cartridge ROM goes.");
            }

            offset += length;
        }

        // An Ocean cartridge's second chip loads at $A000 with its bank numbers following the first chip's, 16 to 31 on
        // a 256K cartridge; the constructor puts it back after the first.
        if (type == C64CartridgeType.Ocean && high.FindIndex(bank => bank is not null) is > 0 and int first)
        {
            high.RemoveRange(0, first);
        }

        try
        {
            return new(type, exrom, game, low, high, name);
        }
        catch (ArgumentException e)
        {
            throw new InvalidDataException(e.Message, e);
        }

        static void Put(List<byte[]?> banks, int bank, byte[] bytes)
        {
            while (banks.Count <= bank)
            {
                banks.Add(item: null);
            }

            banks[bank] = bytes;
        }
    }

    /// <summary>
    ///  Writes the cartridge as a VICE <c>.crt</c>: its header, then a CHIP packet for each bank of ROML and ROMH.
    /// </summary>
    /// <returns>The file's bytes.</returns>
    public byte[] ToCrt()
    {
        using MemoryStream stream = new();
        Span<byte> header = stackalloc byte[0x40];
        header.Clear();
        CrtSignature.CopyTo(header);
        BinaryPrimitives.WriteInt32BigEndian(header[0x10..], 0x40);
        BinaryPrimitives.WriteUInt16BigEndian(header[0x14..], 0x0100);
        BinaryPrimitives.WriteUInt16BigEndian(header[0x16..], (ushort)Type);
        header[0x18] = _exromAtReset ? (byte)1 : (byte)0;
        header[0x19] = _gameAtReset ? (byte)1 : (byte)0;
        System.Text.Encoding.ASCII.GetBytes(Name.AsSpan(0, Math.Min(Name.Length, 0x20)), header[0x20..]);
        stream.Write(header);

        bool ultimax = _exromAtReset && !_gameAtReset;
        if (Type == C64CartridgeType.Ocean)
        {
            // A second chip, as a 256K cartridge's banks 16-31 are, loads at $A000.
            for (int bank = 0; bank < _romL.Length; bank++)
            {
                Chip(_romL, bank, _secondChip > 0 && bank >= _secondChip ? 0xA000 : 0x8000);
            }

            return stream.ToArray();
        }

        for (int bank = 0; bank < Math.Max(_romL.Length, _romH.Length); bank++)
        {
            Chip(_romL, bank, 0x8000);
            Chip(_romH, bank, ultimax ? 0xE000 : 0xA000);
        }

        return stream.ToArray();

        void Chip(byte[]?[] banks, int bank, int address)
        {
            if (bank >= banks.Length || banks[bank] is not { } bytes)
            {
                return;
            }

            Span<byte> packet = stackalloc byte[0x10];
            ChipSignature.CopyTo(packet);
            BinaryPrimitives.WriteInt32BigEndian(packet[4..], 0x10 + bytes.Length);
            BinaryPrimitives.WriteUInt16BigEndian(packet[8..], 0);
            BinaryPrimitives.WriteUInt16BigEndian(packet[10..], (ushort)bank);
            BinaryPrimitives.WriteUInt16BigEndian(packet[12..], (ushort)address);
            BinaryPrimitives.WriteUInt16BigEndian(packet[14..], (ushort)bytes.Length);
            stream.Write(packet);
            stream.Write(bytes);
        }
    }
}
