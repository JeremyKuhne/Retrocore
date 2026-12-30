// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Msx;

/// <summary>
///  An MSX cartridge: up to 64K of ROM at a fixed address, or more on a board that switches banks, some with
///  battery-backed RAM or a sound chip.
/// </summary>
/// <remarks>
///  <para>
///   An image (<c>.rom</c> or <c>.bin</c>) is the ROM's bytes. <see cref="MsxCartridgeBoards.Guess"/> tells the
///   board from them, and <see cref="MsxCartridgeBoard"/> what each does. A board starts, at power on and after a
///   reset, with the first banks in order in its windows, on ASCII's boards with bank 0 in all of them, or on
///   R-Type's with its last bank and then bank 0.
///  </para>
///  <para>
///   An image without bank switching doesn't say where it goes. A cartridge's header, 16
///   bytes that start with <c>AB</c>, is at <c>$4000</c> or <c>$8000</c>, and holds the addresses of its INIT and
///   STATEMENT routines, its DEVICE routine and its BASIC program's TEXT (<i>MSX2 Technical Handbook</i>, chapter 5,
///   7.3.1). So the image is placed (<see cref="PlaceOf"/>):
///  </para>
///  <list type="bullet">
///   <item>
///    <description>
///     At <c>$0000</c> if it has a header <c>$4000</c> bytes in and none at its start.
///    </description>
///   </item>
///   <item>
///    <description>
///     At <c>$8000</c> if it is up to 16K and the first of its header's addresses that isn't 0 is from <c>$8000</c>
///     to <c>$BFFF</c>, as a BASIC program's always is.
///    </description>
///   </item>
///   <item>
///    <description>
///     At <c>$4000</c> otherwise; an image of more than 48K, which wouldn't fit there, at <c>$0000</c>.
///    </description>
///   </item>
///  </list>
///  <para>
///   This is the model's rule, not the standard's: the header says enough to run every program, but a real cartridge's
///   wiring decides. An image of 8K or less repeats through its 16K page, as a ROM selected by the slot's <c>CS1</c> or
///   <c>CS2</c>, which each cover a page, does when A13 goes nowhere. Every other address is empty.
///  </para>
/// </remarks>
public sealed class MsxCartridge
{
    /// <summary>
    ///  The largest cartridge without bank switching.
    /// </summary>
    public const int MaximumStandardSize = 0x10000;

    /// <summary>
    ///  The largest cartridge: 256 banks of 8K, as many as a byte selects.
    /// </summary>
    public const int MaximumSize = 0x200000;

    /// <summary>
    ///  The size of a bank, or of half of one on the boards with 16K windows.
    /// </summary>
    internal const int BankSize = 0x2000;

    /// <summary>
    ///  The bank of <see cref="MsxCartridgeBoard.Ascii16Ram"/>'s RAM.
    /// </summary>
    internal const int Ascii16RamBank = 0x10;

    /// <summary>
    ///  The size of a page, and of a bank on the boards with 16K windows.
    /// </summary>
    internal const int PageSize = 0x4000;

    /// <summary>
    ///  The bank that <see cref="MsxCartridgeBoard.RType"/> keeps at <c>$4000</c>: the last 16K, on the second of its
    ///  two ROMs, which holds what is at the first's end too.
    /// </summary>
    internal const int RTypeLast = 0x17;

    private const int SmallSize = 0x2000;

    // The first window, and the bank at $9000 that shows the SCC.
    private const int WindowStart = 0x4000;
    private const int WindowEnd = 0xC000;
    private const byte SccBank = 0x3F;

    // Game Master 2's bits that show the RAM and choose its half.
    private const byte GameMasterRam = 0x10;
    private const byte GameMasterHalf = 0x20;

    private readonly byte[] _rom;
    private readonly byte[] _ram;

    // The bank chosen for each 8K window; a 16K window's is in both of its halves.
    private readonly byte[] _banks = new byte[4];

    /// <summary>
    ///  Creates the cartridge on the board that its program is for, placed by its header if that is ROM alone.
    /// </summary>
    /// <param name="image">The ROM's bytes, copied: 1 byte to 2M, in whole 8K banks if over 64K.</param>
    /// <exception cref="ArgumentException">The image is empty, too large or not whole banks.</exception>
    public MsxCartridge(ReadOnlySpan<byte> image)
        : this(image, MsxCartridgeBoards.Guess(image))
    {
    }

    /// <summary>
    ///  Creates the cartridge on a board, placed by its header if that is <see cref="MsxCartridgeBoard.Standard"/>.
    /// </summary>
    /// <param name="image">
    ///  The ROM's bytes, copied: 1 byte to 64K, or on a board that switches banks, whole 8K banks up to 2M.
    /// </param>
    /// <param name="board">The board.</param>
    /// <exception cref="ArgumentException">The image is empty, too large or not whole banks.</exception>
    public MsxCartridge(ReadOnlySpan<byte> image, MsxCartridgeBoard board)
    {
        if (board == MsxCartridgeBoard.Standard)
        {
            CheckStandardSize(image.Length);
            Start = PlaceOf(image);
        }
        else
        {
            if (image.IsEmpty || image.Length > MaximumSize || image.Length % BankSize != 0)
            {
                throw new ArgumentException(
                    $"An MSX cartridge that switches banks is whole 8K banks up to 2M, not {image.Length} bytes.",
                    nameof(image));
            }

            Start = WindowStart;
        }

        Board = board;
        _rom = image.ToArray();
        _ram = new byte[board switch
        {
            MsxCartridgeBoard.Ascii8Ram or MsxCartridgeBoard.GameMaster2 => 0x2000,
            MsxCartridgeBoard.Ascii16Ram => 0x800,
            _ => 0
        }];

        if (board == MsxCartridgeBoard.KonamiScc) { Scc = new(); }
        Reset();
    }

    /// <summary>
    ///  Creates a cartridge without bank switching at an address.
    /// </summary>
    /// <param name="image">The ROM's bytes, copied: 1 byte to 64K.</param>
    /// <param name="start">The address of its first byte, at the start of a 16K page.</param>
    /// <exception cref="ArgumentException">The image is empty, or doesn't fit from there.</exception>
    public MsxCartridge(ReadOnlySpan<byte> image, ushort start)
    {
        CheckStandardSize(image.Length);
        if (start % PageSize != 0 || start + image.Length > MaximumStandardSize)
        {
            throw new ArgumentException(
                $"A cartridge of {image.Length} bytes doesn't go at ${start:X4}.",
                nameof(start));
        }

        _rom = image.ToArray();
        _ram = [];
        Start = start;
    }

    /// <summary>
    ///  Gets the board.
    /// </summary>
    public MsxCartridgeBoard Board { get; }

    /// <summary>
    ///  Gets the address of the image's first byte, or of the first window on a board that switches banks.
    /// </summary>
    public ushort Start { get; }

    /// <summary>
    ///  Gets the image's size.
    /// </summary>
    public int Size => _rom.Length;

    /// <summary>
    ///  Gets the battery-backed RAM, empty on a board without any.
    /// </summary>
    public Span<byte> Ram => _ram;

    /// <summary>
    ///  Gets the sound chip, or null on a board without one. The machine's mixer runs it when it needs its sound, so
    ///  <see cref="K051649.Output"/> can be from some clocks ago.
    /// </summary>
    public K051649? Scc { get; }

    /// <summary>
    ///  Gets the banks chosen for the four 8K windows from <c>$4000</c>; a 16K window's is in both its halves. They
    ///  mean nothing on <see cref="MsxCartridgeBoard.Standard"/>.
    /// </summary>
    public ReadOnlySpan<byte> Banks => _banks;

    /// <summary>
    ///  Gets the address an image without bank switching goes at, by its header and size.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <returns>The address of its first byte.</returns>
    public static ushort PlaceOf(ReadOnlySpan<byte> image)
    {
        if (!HasHeader(image))
        {
            bool second = image.Length > PageSize && HasHeader(image[PageSize..]);
            return (ushort)(second || image.Length > MaximumStandardSize - PageSize ? 0 : PageSize);
        }

        if (image.Length > MaximumStandardSize - PageSize) { return 0; }
        if (image.Length > PageSize) { return PageSize; }

        // INIT, STATEMENT, DEVICE and TEXT.
        for (int offset = 2; offset < 10; offset += 2)
        {
            int address = image[offset] | (image[offset + 1] << 8);
            if (address != 0) { return (ushort)(address is >= 0x8000 and < 0xC000 ? 0x8000 : PageSize); }
        }

        return PageSize;
    }

    /// <summary>
    ///  Gets whether the cartridge answers an address.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>Whether it does.</returns>
    public bool Answers(ushort address) => Board == MsxCartridgeBoard.Standard
        ? Offset(address) >= 0
        : address is >= WindowStart and < WindowEnd;

    /// <summary>
    ///  Reads the cartridge; nothing in it changes by being read.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The byte, or <c>$FF</c> where it doesn't answer.</returns>
    public byte Read(ushort address)
    {
        if (Board == MsxCartridgeBoard.Standard)
        {
            int offset = Offset(address);
            return offset < 0 ? (byte)0xFF : _rom[offset];
        }

        if (address is < WindowStart or >= WindowEnd) { return 0xFF; }
        if (Scc is { } scc && ShowsScc(address)) { return scc.Read(address); }
        int ram = RamOffset(address);
        return ram >= 0 ? _ram[ram] : _rom[RomOffset(address)];
    }

    /// <summary>
    ///  Writes to the cartridge: to its RAM, its sound chip or the registers that switch banks.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="value">The value.</param>
    public void Write(ushort address, byte value)
    {
        if (address is < WindowStart or >= WindowEnd) { return; }
        int window = (address - WindowStart) >> 13;
        switch (Board)
        {
            case MsxCartridgeBoard.Konami when window > 0:
                _banks[window] = value;
                break;
            case MsxCartridgeBoard.KonamiScc when (address & 0x1800) == 0x1000:
                _banks[window] = value;
                break;
            case MsxCartridgeBoard.KonamiScc when Scc is { } scc && ShowsScc(address):
                scc.Write(address, value);
                break;
            case MsxCartridgeBoard.Ascii8 or MsxCartridgeBoard.Ascii8Ram when window == 1:
                _banks[(address >> 11) & 3] = value;
                break;
            case MsxCartridgeBoard.Ascii16 or MsxCartridgeBoard.Ascii16Ram when window == 1:
                if ((address & 0x0800) == 0) { SetWide((address >> 12) & 1, value); }
                break;
            case MsxCartridgeBoard.Ascii8Ram or MsxCartridgeBoard.Ascii16Ram when window > 1:
                WriteRam(address, value);
                break;
            case MsxCartridgeBoard.GameMaster2 when window > 0 && (address & 0x1000) == 0:
                _banks[window] = value;
                break;
            case MsxCartridgeBoard.GameMaster2 when window == 3:
                WriteRam(address, value);
                break;
            case MsxCartridgeBoard.RType when address is >= 0x7000 and < 0x8000:
                SetWide(half: 1, value);
                break;
        }
    }

    /// <summary>
    ///  Puts the banks back as they start and silences the sound chip; the RAM keeps what it holds.
    /// </summary>
    internal void Reset()
    {
        bool inOrder =
            Board is MsxCartridgeBoard.Konami or MsxCartridgeBoard.KonamiScc or MsxCartridgeBoard.GameMaster2;

        for (int window = 0; window < _banks.Length; window++) { _banks[window] = (byte)(inOrder ? window : 0); }
        if (Board == MsxCartridgeBoard.RType) { SetWide(half: 0, RTypeLast); }
        Scc?.Reset();
    }

    private static void CheckStandardSize(int length)
    {
        if (length is 0 or > MaximumStandardSize)
        {
            throw new ArgumentException(
                $"An MSX cartridge without bank switching is 1 byte to 64K, not {length} bytes.");
        }
    }

    /// <summary>
    ///  Gets whether a cartridge's header starts an image.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <returns>Whether it does.</returns>
    internal static bool HasHeader(ReadOnlySpan<byte> image) =>
        image.Length >= 16 && image[0] == (byte)'A' && image[1] == (byte)'B';

    private int Offset(ushort address)
    {
        int offset = address - Start;
        if (_rom.Length <= SmallSize && offset is >= SmallSize and < PageSize) { offset -= SmallSize; }
        return offset >= 0 && offset < _rom.Length ? offset : -1;
    }

    private void SetWide(int half, byte value)
    {
        _banks[half * 2] = value;
        _banks[(half * 2) + 1] = value;
    }

    private void WriteRam(ushort address, byte value)
    {
        int offset = RamOffset(address);
        if (offset >= 0) { _ram[offset] = value; }
    }

    // The bank's bits above the six that the chip decodes don't count.
    private bool ShowsScc(ushort address) =>
        address is >= 0x9800 and < 0xA000 && (_banks[2] & SccBank) == SccBank;

    // Where an address is in the RAM, or -1 where its window shows ROM.
    private int RamOffset(ushort address)
    {
        int bank = _banks[(address - WindowStart) >> 13];
        return Board switch
        {
            MsxCartridgeBoard.Ascii8Ram when bank == _rom.Length / BankSize => address & 0x1FFF,
            MsxCartridgeBoard.Ascii16Ram when bank == Ascii16RamBank => address & 0x07FF,
            MsxCartridgeBoard.GameMaster2 when (bank & GameMasterRam) != 0 =>
                (address & 0x0FFF) | ((bank & GameMasterHalf) == 0 ? 0 : 0x1000),
            _ => -1
        };
    }

    // Where an address is in the ROM, which repeats if it has fewer banks than the bank's number.
    private int RomOffset(ushort address)
    {
        int bank = _banks[(address - WindowStart) >> 13];
        int offset = Board switch
        {
            MsxCartridgeBoard.Ascii16 or MsxCartridgeBoard.Ascii16Ram => (bank * PageSize) | (address & 0x3FFF),

            // Bit 4 selects the second, 128K ROM, which has no use for bit 3.
            MsxCartridgeBoard.RType => ((bank & ((bank & 0x10) != 0 ? 0x17 : 0x0F)) * PageSize) | (address & 0x3FFF),
            MsxCartridgeBoard.GameMaster2 => ((bank & 0x0F) * BankSize) | (address & 0x1FFF),
            _ => (bank * BankSize) | (address & 0x1FFF)
        };

        return offset % _rom.Length;
    }
}
