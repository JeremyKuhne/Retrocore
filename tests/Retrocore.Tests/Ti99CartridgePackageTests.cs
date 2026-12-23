// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Ti99;
using System.IO.Compression;
using System.Text;

namespace Retrocore.Tests;

/// <summary>
///  <c>.rpk</c> cartridge packages, laid out as Ninerpedia's "MESS cartridge handling" page describes them: a ZIP of
///  the dumps and <c>layout.xml</c>.
/// </summary>
[TestClass]
public class Ti99CartridgePackageTests
{
    /// <summary>
    ///  A standard board's package gives its ROM and GROM dumps to their sockets, the GROMs padded to 8 KB each.
    /// </summary>
    [TestMethod]
    public void ReadsTheStandardBoard()
    {
        byte[] groms = new byte[Tmc0430.Space + 4];
        groms[Tmc0430.Space] = 0x44;
        byte[] package = Package(
            Layout("standard", ("romimage", "gamec.bin", "rom_socket"), ("gromimage", "gameg.bin", "grom_socket")),
            ("gamec.bin", [0xAA, 0x55]),
            ("gameg.bin", groms));

        Ti99CartridgePackage.IsPackage(package).Should().BeTrue();
        Ti99CartridgePackage.IsPackage([0xAA, 0x55]).Should().BeFalse("a ROM image is not a ZIP");
        Ti99Cartridge cartridge = Ti99CartridgePackage.Read(package);
        cartridge.Peek(0x6001).Should().Be(0x55);
        cartridge.Groms.Select(grom => grom.Number).Should().Equal(3, 4);
    }

    /// <summary>
    ///  A paged board's package gives each bank's dump to its socket, the second bank's to <c>rom2_socket</c>, as
    ///  Extended BASIC's has.
    /// </summary>
    [TestMethod]
    public void ReadsThePagedBoard()
    {
        byte[] package = Package(
            Layout(
                "paged",
                ("romimage", "xbc.bin", "rom_socket"),
                ("rom2image", "xbd.bin", "rom2_socket"),
                ("gromimage", "xbg.bin", "grom_socket")),
            ("xbc.bin", [0x11, 0x22]),
            ("xbd.bin", [0x33, 0x44]),
            ("xbg.bin", new byte[Tmc0430.Size]));

        Ti99Cartridge cartridge = Ti99CartridgePackage.Read(package);
        cartridge.Board.Should().Be(Ti99CartridgeBoard.Paged);
        cartridge.Peek(0x6000).Should().Be(0x11);
        cartridge.Write(0x6002, 0);
        cartridge.Peek(0x6000).Should().Be(0x33);
        cartridge.Groms.Should().ContainSingle();
    }

    /// <summary>
    ///  Mini Memory's package gives its ROM and GROM dumps to their sockets and names its RAM, 4 KB kept outside the
    ///  package, which is read as zeros; a RAM of another size is refused.
    /// </summary>
    [TestMethod]
    public void ReadsMiniMemorysBoard()
    {
        string layout = """
            <?xml version="1.0" encoding="utf-8"?>
            <romset version="1.0">
               <resources>
                  <rom id="gromimage" file="minimemg.bin"/>
                  <rom id="romimage" file="minimemc.bin"/>
                  <ram id="bufferedRam" type="persistent" file="minimem.nv" length="LENGTH"/>
               </resources>
               <configuration>
                  <pcb type="minimem">
                     <socket id="rom_socket" uses="romimage"/>
                     <socket id="grom_socket" uses="gromimage"/>
                     <socket id="ram_socket" uses="bufferedRam"/>
                  </pcb>
               </configuration>
            </romset>
            """;

        (string, byte[])[] dumps = [("minimemc.bin", [0x22, 0x33]), ("minimemg.bin", new byte[Tmc0430.Size])];
        Ti99Cartridge cartridge = Ti99CartridgePackage.Read(Package(layout.Replace("LENGTH", "4096"), dumps));
        cartridge.Peek(0x6001).Should().Be(0x33);
        cartridge.Ram.Length.Should().Be(Ti99Cartridge.MiniMemoryRamSize);
        cartridge.Peek(0x7000).Should().Be(0);
        cartridge.Groms.Should().ContainSingle();

        byte[] space = new byte[Ti99Cartridge.RomSpace];
        space[0x1000] = 0xA5;
        (string, byte[])[] whole = [("minimemc.bin", space), ("minimemg.bin", new byte[Tmc0430.Size])];
        Ti99Cartridge dumped = Ti99CartridgePackage.Read(Package(layout.Replace("LENGTH", "4096"), whole));
        dumped.Rom.Length.Should().Be(0x1000, "a dump of the whole space has the ROM in its first half");
        dumped.Peek(0x7000).Should().Be(0);

        Refused(Package(layout.Replace("LENGTH", "2048"), dumps)).Should().Match("*2048 bytes*4096*");
        string ramless = layout.Replace("bufferedRam\" type", "other\" type").Replace("LENGTH", "4096");
        Refused(Package(ramless, dumps)).Should().Match("*no <ram> resource \"bufferedRam\"*");
    }

    /// <summary>
    ///  The boards with one ROM of many banks read by their types, with a ROM as large as the board takes, past a GROM
    ///  dump's limit, and refuse a larger one.
    /// </summary>
    /// <param name="type">The layout's type.</param>
    /// <param name="board">The board.</param>
    [TestMethod]
    [DataRow("paged379i", Ti99CartridgeBoard.Paged379)]
    [DataRow("paged378", Ti99CartridgeBoard.Paged378)]
    [DataRow("paged377", Ti99CartridgeBoard.Paged377)]
    [DataRow("pagedcru", Ti99CartridgeBoard.PagedCru)]
    public void ReadsTheBankedBoards(string type, Ti99CartridgeBoard board)
    {
        int most = Ti99Cartridge.MaximumRom(board);
        string layout = Layout(type, ("r", "c.bin", "rom_socket"));
        Ti99Cartridge cartridge = Ti99CartridgePackage.Read(Package(layout, ("c.bin", new byte[most])));
        cartridge.Board.Should().Be(board);
        cartridge.BankCount.Should().Be(most / Ti99Cartridge.RomSpace);
        Refused(Package(layout, ("c.bin", new byte[most + 1]))).Should().Match("*c.bin is*past what a cartridge holds*");
    }

    /// <summary>
    ///  SUPER SPACE II's package names 32 KB of RAM and has no ROM socket; an MBX cartridge's names 1 KB of RAM, which
    ///  the board has when the package leaves the socket out; and <c>gromemu</c> has GROMs of 8 KB beside a paged ROM.
    /// </summary>
    [TestMethod]
    public void ReadsTheOtherBoards()
    {
        string layout = """
            <romset version="1.0">
               <resources><rom id="g" file="g.bin"/><ram id="m" file="m.nv" length="LENGTH"/></resources>
               <configuration>
                  <pcb type="TYPE"><socket id="grom_socket" uses="g"/><socket id="ram_socket" uses="m"/></pcb>
               </configuration>
            </romset>
            """;

        (string, byte[]) grom = ("g.bin", new byte[Tmc0430.Size]);
        string super = layout.Replace("TYPE", "super");
        Ti99Cartridge space = Ti99CartridgePackage.Read(Package(super.Replace("LENGTH", "32768"), grom));
        space.Board.Should().Be(Ti99CartridgeBoard.SuperSpace);
        space.Ram.Length.Should().Be(0x8000);
        space.Groms.Should().ContainSingle();
        Refused(Package(super.Replace("LENGTH", "4096"), grom)).Should().Match("*4096 bytes*32768*");
        string rom = Refused(Package(Layout("super", ("r", "c.bin", "rom_socket")), ("c.bin", [0])));
        rom.Should().Match("*\"super\" board has no socket \"rom_socket\"*");

        string mbx = layout.Replace("TYPE", "mbx").Replace("LENGTH", "1024");
        Ti99CartridgePackage.Read(Package(mbx, grom)).Ram.Length.Should().Be(0x400);
        byte[] four = new byte[Ti99Cartridge.MbxRomSize];
        four[^1] = 0x44;
        byte[] package = Package(Layout("mbx", ("r", "c.bin", "rom_socket")), ("c.bin", four));
        Ti99Cartridge ramless = Ti99CartridgePackage.Read(package);
        ramless.Ram.Length.Should().Be(0x400);
        ramless.Write(0x6FFE, 3);
        ramless.Read(0x7FFF).Should().Be(0x44);

        byte[] groms = new byte[Tmc0430.Space];
        Ti99Cartridge emulated = Ti99CartridgePackage.Read(Package(
            Layout(
                "gromemu",
                ("g", "g.bin", "grom_socket"),
                ("r", "c.bin", "rom_socket"),
                ("s", "d.bin", "rom2_socket")),
            ("g.bin", groms),
            ("c.bin", [1]),
            ("d.bin", [2])));

        emulated.Board.Should().Be(Ti99CartridgeBoard.Paged);
        emulated.Groms[0].Contents.Length.Should().Be(Tmc0430.Space);
    }

    /// <summary>
    ///  A bare ROM image up to 8 KB is the standard board's; a larger one is a latched board's, the 74LS379's when its
    ///  name ends in 9 or 3, else the 74LS378's or past its 512 KB the 74LS377's, with GROMs beside it. One that isn't
    ///  whole banks, or is past its board's space, is refused.
    /// </summary>
    /// <param name="name">The file's name.</param>
    /// <param name="kilobytes">Its size.</param>
    /// <param name="board">The board.</param>
    [TestMethod]
    [DataRow("game9.bin", 8, Ti99CartridgeBoard.Standard)]
    [DataRow("game8.bin", 16, Ti99CartridgeBoard.Paged378)]
    [DataRow("roms.9/game.bin", 512, Ti99CartridgeBoard.Paged378)]
    [DataRow("game9.bin", 128, Ti99CartridgeBoard.Paged379)]
    [DataRow("GAME3.BIN", 32, Ti99CartridgeBoard.Paged379)]
    [DataRow("game8.bin", 1024, Ti99CartridgeBoard.Paged377)]
    public void ABareImagesNameAndSizePickItsBoard(string name, int kilobytes, Ti99CartridgeBoard board)
    {
        byte[] groms = new byte[Tmc0430.Size];
        Ti99Cartridge cartridge = Ti99CartridgePackage.FromImage(name, new byte[kilobytes * 1024], groms);
        cartridge.Board.Should().Be(board);
        cartridge.Groms.Should().ContainSingle();

        Action odd = () => Ti99CartridgePackage.FromImage(name, new byte[0x2001], []);
        odd.Should().Throw<InvalidDataException>().WithMessage("*8 KB a bank*");
        Action uneven = () => Ti99CartridgePackage.FromImage("game9.bin", new byte[0x6000], []);
        uneven.Should().Throw<InvalidDataException>().WithMessage("*1, 2, 4, 8 or 16 of them.");
        Action big = () => Ti99CartridgePackage.FromImage(name, new byte[0x202000], []);
        big.Should().Throw<InvalidDataException>().WithMessage("*at most * KB.");
    }

    /// <summary>
    ///  A package of GROMs alone, as Editor/Assembler's is, has no ROM.
    /// </summary>
    [TestMethod]
    public void ReadsGromsAlone()
    {
        byte[] package = Package(
            Layout("standard", ("gromimage", "ed-assmg.bin", "grom_socket")),
            ("ed-assmg.bin", new byte[Tmc0430.Size]));

        Ti99Cartridge cartridge = Ti99CartridgePackage.Read(package);
        cartridge.Rom.IsEmpty.Should().BeTrue();
        cartridge.Groms.Should().ContainSingle();

        byte[] upper = Package(
            Layout("standard", ("gromimage", "ED-ASSMG.BIN", "grom_socket")),
            ("ed-assmg.bin", new byte[Tmc0430.Size]));

        Ti99CartridgePackage.Read(upper).Groms.Should().ContainSingle("a name in another case still finds its file");
    }

    /// <summary>
    ///  Packages are refused for an unknown board, a second bank on the standard board, a bank too large, a
    ///  missing layout or dump, a socket the board doesn't have, a malformed layout or one filling a socket twice, a
    ///  board with no type, and a dump too large for it.
    /// </summary>
    [TestMethod]
    public void RefusesWhatItCannotRead()
    {
        byte[] unknown = Package(Layout("paged7", ("r", "c.bin", "rom_socket")), ("c.bin", [0]));
        Refused(unknown).Should().Match("*\"paged7\"*isn't one read here*");
        string second = Refused(Package(Layout("standard", ("r", "d.bin", "rom2_socket")), ("d.bin", [0])));
        second.Should().Match("*\"standard\" board has no socket \"rom2_socket\"*");
        string bigBank = Refused(Package(Layout("paged", ("r", "d.bin", "rom2_socket")), ("d.bin", new byte[0x2001])));
        bigBank.Should().Match("*8 KB*");
        bigBank.Should().NotContain("Parameter");
        Refused(Package(layout: null, ("c.bin", [0]))).Should().Match("*no layout.xml*");
        Refused(Package(Layout("standard", ("r", "c.bin", "rom_socket")))).Should().Match("*no c.bin*");
        string ram = Refused(Package(Layout("standard", ("r", "c.bin", "ram_socket")), ("c.bin", [0])));
        ram.Should().Match("*no socket \"ram_socket\"*");
        Refused(Package(layout: "<romset>")).Should().Match("*not well-formed*");
        string twice = Refused(Package(
            Layout("standard", ("a", "c.bin", "rom_socket"), ("b", "c.bin", "rom_socket")),
            ("c.bin", [0])));

        twice.Should().Match("*\"rom_socket\" twice*");
        string big = Refused(Package(Layout("standard", ("r", "c.bin", "rom_socket")), ("c.bin", new byte[0x2001])));
        big.Should().Match("*8 KB*");
        big.Should().NotContain("Parameter");
        string untyped = Refused(Package(layout: "<romset><configuration><pcb/></configuration></romset>"));
        untyped.Should().Match("*<pcb> has no type attribute*");
    }

    /// <summary>
    ///  A dump whose package declares a size within the limit, but holds more, is refused.
    /// </summary>
    [TestMethod]
    public void RefusesAFileWhoseHeaderUnderstatesItsSize()
    {
        byte[] package = Package(
            Layout("standard", ("g", "g.bin", "grom_socket")),
            ("g.bin", new byte[0xA001]));

        // Claim one byte in the local header and the central directory. .NET's reader stops at the declared size and
        // refuses the checksum, so this shows the package refused, not which check refused it.
        Patch(package, [(byte)'P', (byte)'K', 3, 4], 22);
        Patch(package, [(byte)'P', (byte)'K', 1, 2], 24);
        Action read = () => Ti99CartridgePackage.Read(package);
        read.Should().Throw<InvalidDataException>();
    }

    // Sets g.bin's uncompressed size to 1 in each record with the signature, at the offset from it.
    private static void Patch(byte[] package, byte[] signature, int offset)
    {
        int nameOffset = signature[2] == 3 ? 30 : 46;
        for (int at = 0; at + nameOffset + 5 <= package.Length; at++)
        {
            if (package.AsSpan(at, 4).SequenceEqual(signature)
                && package.AsSpan(at + nameOffset, 5).SequenceEqual("g.bin"u8))
            {
                BitConverter.TryWriteBytes(package.AsSpan(at + offset, 4), 1u).Should().BeTrue();
            }
        }
    }

    // The message the package is refused with.
    private static string Refused(byte[] package)
    {
        Action read = () => Ti99CartridgePackage.Read(package);
        return read.Should().Throw<InvalidDataException>().Which.Message;
    }

    /// <summary>
    ///  Writes a <c>layout.xml</c> with a board and each dump's resource in its socket.
    /// </summary>
    /// <param name="type">The board.</param>
    /// <param name="dumps">Each dump's resource id, file and socket.</param>
    /// <returns>The layout.</returns>
    internal static string Layout(string type, params (string Id, string File, string Socket)[] dumps) =>
        $"""
        <?xml version="1.0" encoding="utf-8"?>
        <romset version="1.0">
           <resources>
              {string.Concat(dumps.Select(dump => $"<rom id=\"{dump.Id}\" file=\"{dump.File}\"/>"))}
           </resources>
           <configuration>
              <pcb type="{type}">
                 {string.Concat(dumps.Select(dump => $"<socket id=\"{dump.Socket}\" uses=\"{dump.Id}\"/>"))}
              </pcb>
           </configuration>
        </romset>
        """;

    /// <summary>
    ///  Packs a layout and files into a ZIP, as a <c>.rpk</c> is.
    /// </summary>
    /// <param name="layout">The layout, or null for none.</param>
    /// <param name="files">The other files.</param>
    /// <returns>The package's bytes.</returns>
    internal static byte[] Package(string? layout, params (string Name, byte[] Bytes)[] files)
    {
        using MemoryStream stream = new();
        using (ZipArchive archive = new(stream, ZipArchiveMode.Create, leaveOpen: true))
        {
            if (layout is not null) { Add(archive, Ti99CartridgePackage.Layout, Encoding.UTF8.GetBytes(layout)); }
            foreach ((string name, byte[] bytes) in files) { Add(archive, name, bytes); }
        }

        return stream.ToArray();
    }

    private static void Add(ZipArchive archive, string name, byte[] bytes)
    {
        using Stream entry = archive.CreateEntry(name).Open();
        entry.Write(bytes);
    }
}
