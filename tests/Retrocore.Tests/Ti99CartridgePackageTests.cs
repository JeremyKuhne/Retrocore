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
        cartridge.IsPaged.Should().BeTrue();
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

        Refused(Package(layout.Replace("LENGTH", "2048"), dumps)).Should().Match("*2048 bytes*4096*");
        string ramless = layout.Replace("bufferedRam\" type", "other\" type").Replace("LENGTH", "4096");
        Refused(Package(ramless, dumps)).Should().Match("*no <ram> resource \"bufferedRam\"*");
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
    ///  Packages are refused for a board not read yet, a second bank on the standard board, a bank too large, a
    ///  missing layout or dump, a socket the board doesn't have, a malformed layout or one filling a socket twice, a
    ///  board with no type, and a dump too large for it.
    /// </summary>
    [TestMethod]
    public void RefusesWhatItCannotRead()
    {
        byte[] mbx = Package(Layout("mbx", ("r", "c.bin", "rom_socket")), ("c.bin", [0]));
        Refused(mbx).Should().Match("*\"mbx\"*standard, paged and Mini Memory*");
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
