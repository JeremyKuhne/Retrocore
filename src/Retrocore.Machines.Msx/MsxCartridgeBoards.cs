// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;

namespace Retrocore.Machines.Msx;

/// <summary>
///  The cartridge boards' names, and which board an image is for.
/// </summary>
/// <remarks>
///  <para>
///   An image is the ROM's bytes, and nothing in it says what it was soldered to. Its program does: it changes banks
///   with <c>LD (address),A</c>. The boards' registers overlap, but the games for each write mostly at a few addresses
///   that the others' games don't. So the board is the one whose usual addresses appear most in such instructions, and
///   it has RAM if the program selects the RAM's bank with a constant. An image of up to 64K is taken for ROM alone,
///   and one with its header in R-Type's last bank for that. A program that hides its writes is taken for the wrong
///   board, so a launch can name it.
///  </para>
/// </remarks>
public static class MsxCartridgeBoards
{
    // LD (nn),A and LD A,n.
    private const byte StoreA = 0x32;
    private const byte LoadA = 0x3E;

    private const int GameMaster2Size = 0x20000;

    private static readonly (string Name, MsxCartridgeBoard Board)[] s_names =
    [
        ("standard", MsxCartridgeBoard.Standard),
        ("konami", MsxCartridgeBoard.Konami),
        ("konami-scc", MsxCartridgeBoard.KonamiScc),
        ("ascii8", MsxCartridgeBoard.Ascii8),
        ("ascii8-ram", MsxCartridgeBoard.Ascii8Ram),
        ("ascii16", MsxCartridgeBoard.Ascii16),
        ("ascii16-ram", MsxCartridgeBoard.Ascii16Ram),
        ("game-master-2", MsxCartridgeBoard.GameMaster2),
        ("r-type", MsxCartridgeBoard.RType)
    ];

    /// <summary>
    ///  Gets the boards' names, as a launch gives them.
    /// </summary>
    public static IEnumerable<string> Names => s_names.Select(entry => entry.Name);

    /// <summary>
    ///  Gets a board's name.
    /// </summary>
    /// <param name="board">The board.</param>
    /// <returns>The name.</returns>
    public static string NameOf(MsxCartridgeBoard board) => s_names.First(entry => entry.Board == board).Name;

    /// <summary>
    ///  Gets the board a name is for.
    /// </summary>
    /// <param name="name">The name.</param>
    /// <returns>The board, or null for a name that is none's.</returns>
    public static MsxCartridgeBoard? Find(string name)
    {
        foreach ((string known, MsxCartridgeBoard board) in s_names)
        {
            if (known == name) { return board; }
        }

        return null;
    }

    /// <summary>
    ///  Tells an image's board by its size and its program.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <returns>The board.</returns>
    public static MsxCartridgeBoard Guess(ReadOnlySpan<byte> image)
    {
        if (image.Length <= MsxCartridge.MaximumStandardSize) { return MsxCartridgeBoard.Standard; }

        // Every other board starts with bank 0 at $4000, so only R-Type's has its header elsewhere.
        const int LastBank = MsxCartridge.RTypeLast * MsxCartridge.PageSize;
        if (image.Length > LastBank && !MsxCartridge.HasHeader(image) && MsxCartridge.HasHeader(image[LastBank..]))
        {
            return MsxCartridgeBoard.RType;
        }

        int konami = 0;
        int scc = 0;
        int ascii8 = 0;
        int ascii16 = 0;
        bool ascii8Ram = false;
        bool ascii16Ram = false;
        bool gameMasterRam = false;
        int ramBank = image.Length / MsxCartridge.BankSize;
        for (int offset = 2; offset + 2 < image.Length; offset++)
        {
            if (image[offset] != StoreA) { continue; }
            int address = BinaryPrimitives.ReadUInt16LittleEndian(image[(offset + 1)..]);
            int value = image[offset - 2] == LoadA ? image[offset - 1] : -1;
            switch (address)
            {
                case 0x5000 or 0x9000 or 0xB000:
                    scc++;
                    break;
                case 0x8000 or 0xA000:
                    konami++;
                    gameMasterRam |= value is 0x10 or 0x30;
                    break;
                case 0x6800 or 0x7800:
                    ascii8++;
                    ascii8Ram |= value == ramBank;
                    break;
                case 0x67F8 or 0x77F8 or 0x67FF or 0x77FF:
                    ascii16++;
                    ascii16Ram |= value == MsxCartridge.Ascii16RamBank;
                    break;
                case 0x7000:
                    ascii8Ram |= value == ramBank;
                    ascii16Ram |= value == MsxCartridge.Ascii16RamBank;
                    break;
            }
        }

        // A program that writes at none of these, or only at $6000 or $7000, where most boards answer, is taken for one
        // with 16K windows, which needs no other address.
        int most = Math.Max(Math.Max(konami, scc), Math.Max(ascii8, ascii16));
        if (most == ascii16) { return ascii16Ram ? MsxCartridgeBoard.Ascii16Ram : MsxCartridgeBoard.Ascii16; }
        if (most == ascii8) { return ascii8Ram ? MsxCartridgeBoard.Ascii8Ram : MsxCartridgeBoard.Ascii8; }
        if (most == scc) { return MsxCartridgeBoard.KonamiScc; }
        return gameMasterRam && image.Length == GameMaster2Size
            ? MsxCartridgeBoard.GameMaster2
            : MsxCartridgeBoard.Konami;
    }
}
