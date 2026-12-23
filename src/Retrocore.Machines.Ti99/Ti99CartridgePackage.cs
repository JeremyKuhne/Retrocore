// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.IO.Compression;
using System.Xml;
using System.Xml.Linq;

namespace Retrocore.Machines.Ti99;

/// <summary>
///  Reads a <c>.rpk</c> cartridge package: a ZIP of the cartridge's dumps and <c>layout.xml</c>, which names the board
///  and which dump goes in which of its sockets.
/// </summary>
/// <remarks>
///  <para>
///   The format is MESS's, as Ninerpedia's "MESS cartridge handling" page describes it: the root element
///   <c>romset</c>; each dump a <c>rom</c> element of <c>resources</c>, with an <c>id</c> and a <c>file</c>; and in
///   <c>configuration</c>, a <c>pcb</c> element whose <c>type</c> is the board, with a <c>socket</c> element for each
///   dump it uses, its <c>id</c> the socket and <c>uses</c> the resource. The <c>standard</c> board has 0 or 1 ROM
///   (<c>rom_socket</c>) and 0 or 1 GROM dump (<c>grom_socket</c>), every GROM in one dump, each padded to 8 KB. The
///   <c>paged</c> board adds the second bank's ROM (<c>rom2_socket</c>). The <c>minimem</c> board adds RAM
///   (<c>ram_socket</c>), which names a <c>ram</c> resource with its <c>length</c>, 4096 bytes, and the file its
///   contents are kept in outside the package; the RAM read here is zeros, for a host to fill.
///  </para>
///  <para>
///   The <c>super</c> board is SUPER SPACE II's: 32768 bytes of RAM and 0 or 1 GROM dump. The <c>mbx</c> board has 1
///   ROM, 1024 bytes of RAM and 0 or 1 GROM dump; packages in circulation leave the ROM's or the RAM's socket out,
///   and the board has its RAM anyway. <c>paged379i</c>, <c>paged378</c>, <c>paged377</c> and <c>pagedcru</c> have one
///   ROM, with all the banks. <c>gromemu</c> has the paged board's sockets, and emulated GROMs that fill their 8 KB.
///   A GROM dump is taken on every board.
///  </para>
/// </remarks>
public static class Ti99CartridgePackage
{
    /// <summary>
    ///  The file in the package that lays it out.
    /// </summary>
    public const string Layout = "layout.xml";

    // The most bytes read of the layout and of a GROM dump, the GROMs' 40 KB of space.
    private const int LayoutLimit = 0x10000;
    private const int GromLimit = Ti99Cartridge.MaximumGroms * Chips.Tmc0430.Space;

    /// <summary>
    ///  Gets whether bytes are a ZIP archive, as a package is, by its local file header's signature.
    /// </summary>
    /// <param name="bytes">The file's bytes.</param>
    /// <returns>Whether they are.</returns>
    public static bool IsPackage(ReadOnlySpan<byte> bytes) => bytes is [(byte)'P', (byte)'K', 3, 4, ..];

    /// <summary>
    ///  Reads a package.
    /// </summary>
    /// <param name="bytes">The package's bytes.</param>
    /// <returns>The cartridge.</returns>
    /// <exception cref="InvalidDataException">
    ///  The package is not a ZIP with a layout, the layout is malformed or names a missing dump, a dump is larger
    ///  than its space, a ROM in the 74LS379's order isn't a power of two banks, or its board isn't one read here.
    /// </exception>
    public static Ti99Cartridge Read(byte[] bytes)
    {
        ArgumentNullException.ThrowIfNull(bytes);
        using ZipArchive archive = new(new MemoryStream(bytes, writable: false), ZipArchiveMode.Read);
        ZipArchiveEntry entry = Entry(archive, Layout)
            ?? throw new InvalidDataException(
                $"The cartridge package has no {Layout}; a ZIP of dumps alone, as MAME's software list has, "
                    + "isn't read.");

        XElement root;
        try
        {
            root = XDocument.Load(new MemoryStream(Contents(entry, LayoutLimit))).Root
                ?? throw new InvalidDataException($"{Layout} is empty.");
        }
        catch (XmlException exception)
        {
            throw new InvalidDataException($"{Layout} is not well-formed XML: {exception.Message}", exception);
        }

        if (root.Name.LocalName != "romset")
        {
            throw new InvalidDataException($"{Layout}'s root is <{root.Name.LocalName}>, not <romset>.");
        }

        XElement pcb = root.Element("configuration")?.Element("pcb")
            ?? throw new InvalidDataException($"{Layout} names no board (<configuration><pcb>).");

        string type = Required(pcb, "type");
        Ti99CartridgeBoard board = Board(type);

        byte[]? rom = null, rom2 = null, groms = null, ram = null;
        foreach (XElement socket in pcb.Elements("socket"))
        {
            string id = Required(socket, "id");
            ref byte[]? slot = ref Socket(id, type, board, ref rom, ref rom2, ref groms, ref ram);
            if (slot is not null)
            {
                throw new InvalidDataException($"{Layout} fills the socket \"{id}\" twice.");
            }

            string uses = Required(socket, "uses");
            slot = id == "ram_socket" ? Ram(root, uses, board) : Dump(archive, root, uses, Limit(id, board));
        }

        rom ??= [];
        groms ??= [];
        try
        {
            // A RAM comes up with zeros: the package names the file its battery's contents are kept in outside it,
            // which a host gives the cartridge's RAM.
            return board switch
            {
                _ when type == EmulatedGroms => Ti99Cartridge.EmulatedGroms(rom, rom2 ?? [], groms),
                Ti99CartridgeBoard.Standard => new(rom, groms),
                Ti99CartridgeBoard.Paged => new(rom, rom2 ?? [], groms),
                Ti99CartridgeBoard.MiniMemory => Ti99Cartridge.MiniMemory(MiniMemoryRom(rom), groms, ram: []),
                Ti99CartridgeBoard.SuperSpace => Ti99Cartridge.SuperSpace(groms, ram: []),
                Ti99CartridgeBoard.Mbx => Ti99Cartridge.Mbx(rom, groms, ram: []),
                _ => Ti99Cartridge.Banked(board, rom, groms)
            };
        }
        catch (ArgumentException exception)
        {
            throw Invalid(exception);
        }
    }

    // The board's type whose GROMs are emulated; its ROM is the paged board's.
    private const string EmulatedGroms = "gromemu";

    // The board a layout's type names.
    private static Ti99CartridgeBoard Board(string type) => type switch
    {
        "standard" => Ti99CartridgeBoard.Standard,
        "paged" or EmulatedGroms => Ti99CartridgeBoard.Paged,
        "minimem" => Ti99CartridgeBoard.MiniMemory,
        "super" => Ti99CartridgeBoard.SuperSpace,
        "mbx" => Ti99CartridgeBoard.Mbx,
        "paged379i" => Ti99CartridgeBoard.Paged379,
        "paged378" => Ti99CartridgeBoard.Paged378,
        "paged377" => Ti99CartridgeBoard.Paged377,
        "pagedcru" => Ti99CartridgeBoard.PagedCru,
        _ => throw new InvalidDataException($"The cartridge's board is \"{type}\", which isn't one read here.")
    };

    // Mini Memory's ROM from its dump, which in circulation holds the whole 8 KB of space, the RAM's half as it was
    // when it was dumped.
    private static ReadOnlySpan<byte> MiniMemoryRom(byte[] rom) =>
        rom.Length == Ti99Cartridge.RomSpace ? rom.AsSpan(0, Ti99Cartridge.MiniMemoryRomSize) : rom;

    // The most bytes read of the dump in a socket: enough for a GROM dump, or for the most ROM the board has.
    private static int Limit(string socket, Ti99CartridgeBoard board) =>
        socket == "rom_socket" ? Math.Max(GromLimit, Ti99Cartridge.MaximumRom(board)) : GromLimit;

    /// <summary>
    ///  Makes the standard board's cartridge from its ROM's and GROMs' images, as a package's dumps or loose files.
    /// </summary>
    /// <param name="rom">The ROM's image, up to 8 KB.</param>
    /// <param name="groms">The GROMs' image, GROM 3 first, 8 KB a GROM.</param>
    /// <returns>The cartridge.</returns>
    /// <exception cref="InvalidDataException">An image is larger than its space.</exception>
    public static Ti99Cartridge FromImages(ReadOnlySpan<byte> rom, ReadOnlySpan<byte> groms)
    {
        try
        {
            return new Ti99Cartridge(rom, groms);
        }
        catch (ArgumentException exception)
        {
            throw Invalid(exception);
        }
    }

    // The exception for images that don't fit, without the " (Parameter 'name')" that .NET adds to the message.
    private static InvalidDataException Invalid(ArgumentException exception)
    {
        string message = exception.ParamName is { } name
            ? exception.Message.Replace($" (Parameter '{name}')", "", StringComparison.Ordinal)
            : exception.Message;

        return new InvalidDataException(message, exception);
    }

    /// <summary>
    ///  Makes a cartridge from a ROM image of any size and its GROMs' image, choosing its board: the standard one for
    ///  up to 8 KB, and above that a latched one, by the image's name.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   A bare image doesn't say its board. The <i>Classic99 Manual</i> ("Cartridge ROMs" and its ROM types) gives
    ///   the names in circulation: one ending in <c>9.bin</c>, or <c>3.bin</c> on older ones, is in the 74LS379's
    ///   inverted order, one ending in <c>8.bin</c> in the 74LS378's, and one with neither, as the images distributed
    ///   for flash cartridges, in the 74LS378's too. One past the 74LS378's 512 KB is on the 74LS377's board. Images
    ///   for the CRU-banked boards share the 74LS379's names, so those need a package.
    ///  </para>
    /// </remarks>
    /// <param name="name">The ROM image's file name, or null for none.</param>
    /// <param name="rom">The ROM's image.</param>
    /// <param name="groms">The GROMs' image, GROM 3 first, 8 KB a GROM.</param>
    /// <returns>The cartridge.</returns>
    /// <exception cref="InvalidDataException">
    ///  An image is larger than its space, a banked ROM isn't a multiple of 8 KB, or one in the 74LS379's order isn't a
    ///  power of two banks.
    /// </exception>
    public static Ti99Cartridge FromImage(string? name, ReadOnlySpan<byte> rom, ReadOnlySpan<byte> groms)
    {
        if (rom.Length <= Ti99Cartridge.RomSpace) { return FromImages(rom, groms); }
        if (rom.Length % Ti99Cartridge.RomSpace != 0)
        {
            throw new InvalidDataException(
                $"The ROM image is {rom.Length:N0} bytes; one over 8 KB is a banked cartridge's, 8 KB a bank.");
        }

        try
        {
            return Ti99Cartridge.Banked(BoardOf(name, rom.Length), rom, groms);
        }
        catch (ArgumentException exception)
        {
            throw Invalid(exception);
        }
    }

    // The latched board a bare image is for, by its name's last character and its size.
    private static Ti99CartridgeBoard BoardOf(string? name, int length)
    {
        if (Path.GetFileNameWithoutExtension(name) is [.., '9' or '3']) { return Ti99CartridgeBoard.Paged379; }
        return length > Ti99Cartridge.MaximumRom(Ti99CartridgeBoard.Paged378)
            ? Ti99CartridgeBoard.Paged377
            : Ti99CartridgeBoard.Paged378;
    }

    /// <summary>
    ///  Makes a cartridge on the paged board from its images, as <see cref="Ti99Cartridge"/> takes them, with the
    ///  reason in an <see cref="InvalidDataException"/> when they don't fit.
    /// </summary>
    /// <param name="rom">The first bank's contents from <c>&gt;6000</c>, at most 8 KB.</param>
    /// <param name="rom2">The second bank's contents from <c>&gt;6000</c>, at most 8 KB.</param>
    /// <param name="groms">The GROMs' contents from G<c>&gt;6000</c>, 8 KB of space per GROM; empty for none.</param>
    /// <returns>The cartridge.</returns>
    /// <exception cref="InvalidDataException">An image is too large.</exception>
    public static Ti99Cartridge FromImages(ReadOnlySpan<byte> rom, ReadOnlySpan<byte> rom2, ReadOnlySpan<byte> groms)
    {
        try
        {
            return new Ti99Cartridge(rom, rom2, groms);
        }
        catch (ArgumentException exception)
        {
            throw Invalid(exception);
        }
    }

    // A board's socket by its id: the slot its dump goes in.
    private static ref byte[]? Socket(
        string id,
        string type,
        Ti99CartridgeBoard board,
        ref byte[]? rom,
        ref byte[]? rom2,
        ref byte[]? groms,
        ref byte[]? ram)
    {
        switch (id)
        {
            case "rom_socket" when board is not Ti99CartridgeBoard.SuperSpace:
                return ref rom;
            case "grom_socket":
                return ref groms;
            case "rom2_socket" when board is Ti99CartridgeBoard.Paged:
                return ref rom2;
            case "ram_socket" when RamSize(board) != 0:
                return ref ram;
            default:
                throw new InvalidDataException($"The \"{type}\" board has no socket \"{id}\".");
        }
    }

    // The bytes of RAM on a board.
    private static int RamSize(Ti99CartridgeBoard board) => board switch
    {
        Ti99CartridgeBoard.MiniMemory => Ti99Cartridge.MiniMemoryRamSize,
        Ti99CartridgeBoard.SuperSpace => Ti99Cartridge.SuperSpaceRamSize,
        Ti99CartridgeBoard.Mbx => Ti99Cartridge.MbxRamSize,
        _ => 0
    };

    // The RAM a resource names, which must be the board's; its contents aren't in the package.
    private static byte[] Ram(XElement root, string resource, Ti99CartridgeBoard board)
    {
        IEnumerable<XElement> rams = root.Element("resources")?.Elements("ram") ?? [];
        XElement ram = rams.FirstOrDefault(element => (string?)element.Attribute("id") == resource)
            ?? throw new InvalidDataException($"{Layout} has no <ram> resource \"{resource}\".");

        string length = Required(ram, "length");
        if (!int.TryParse(length, out int size) || size != RamSize(board))
        {
            throw new InvalidDataException(
                $"{Layout}'s RAM \"{resource}\" is {length} bytes; the board's is {RamSize(board)}.");
        }

        return new byte[size];
    }

    // The bytes of the dump a resource names.
    private static byte[] Dump(ZipArchive archive, XElement root, string resource, int limit)
    {
        IEnumerable<XElement> roms = root.Element("resources")?.Elements("rom") ?? [];
        XElement rom = roms.FirstOrDefault(element => (string?)element.Attribute("id") == resource)
            ?? throw new InvalidDataException($"{Layout} has no <rom> resource \"{resource}\".");

        string file = Required(rom, "file");
        ZipArchiveEntry entry = Entry(archive, file)
            ?? throw new InvalidDataException($"The cartridge package has no {file}, which {Layout} names.");

        return Contents(entry, limit);
    }

    // An attribute the layout needs.
    private static string Required(XElement element, string name) =>
        (string?)element.Attribute(name)
            ?? throw new InvalidDataException($"{Layout}'s <{element.Name.LocalName}> has no {name} attribute.");

    // A file in the package by its name, or failing that by its name in any case, as packages made on systems that
    // ignore case may spell it.
    private static ZipArchiveEntry? Entry(ZipArchive archive, string name) =>
        archive.GetEntry(name)
            ?? archive.Entries.FirstOrDefault(
                entry => string.Equals(entry.FullName, name, StringComparison.OrdinalIgnoreCase));

    // A file's bytes, refused past a limit: by the size the package declares before any is read, and by the bytes
    // that arrive, since the declared size may not be the real one.
    private static byte[] Contents(ZipArchiveEntry entry, int limit)
    {
        bool layout = entry.FullName.Equals(Layout, StringComparison.OrdinalIgnoreCase);
        string what = layout ? "past what a layout needs" : "past what a cartridge holds";
        if (entry.Length > limit)
        {
            throw new InvalidDataException($"{entry.FullName} is {entry.Length:N0} bytes, {what}.");
        }

        try
        {
            using Stream stream = entry.Open();
            byte[] buffer = new byte[limit + 1];
            int count = stream.ReadAtLeast(buffer, buffer.Length, throwOnEndOfStream: false);
            if (count > limit)
            {
                throw new InvalidDataException($"{entry.FullName} holds more than {limit:N0} bytes, {what}.");
            }

            return buffer[..count];
        }
        catch (NotSupportedException exception)
        {
            throw new InvalidDataException($"{entry.FullName} cannot be read: {exception.Message}", exception);
        }
    }
}
