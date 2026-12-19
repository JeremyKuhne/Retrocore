// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.IO.Compression;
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
///   (<c>rom_socket</c>) and 0 or 1 GROM dump (<c>grom_socket</c>), every GROM in one dump, each padded to 8 KB.
///  </para>
///  <para>
///   Only the standard board is read so far; the others (<c>paged</c>, <c>minimem</c> and the rest) are refused.
///  </para>
/// </remarks>
public static class Ti99CartridgePackage
{
    /// <summary>
    ///  The file in the package that lays it out.
    /// </summary>
    public const string Layout = "layout.xml";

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
    ///  The package is not a ZIP with a layout, the layout is malformed or names a missing dump, or its board isn't
    ///  one read yet.
    /// </exception>
    public static Ti99Cartridge Read(byte[] bytes)
    {
        ArgumentNullException.ThrowIfNull(bytes);
        using ZipArchive archive = new(new MemoryStream(bytes, writable: false), ZipArchiveMode.Read);
        ZipArchiveEntry entry = archive.GetEntry(Layout)
            ?? throw new InvalidDataException($"The cartridge package has no {Layout}.");

        XElement root;
        using (Stream stream = entry.Open())
        {
            root = XDocument.Load(stream).Root ?? throw new InvalidDataException($"{Layout} is empty.");
        }

        if (root.Name.LocalName != "romset")
        {
            throw new InvalidDataException($"{Layout}'s root is <{root.Name.LocalName}>, not <romset>.");
        }

        XElement pcb = root.Element("configuration")?.Element("pcb")
            ?? throw new InvalidDataException($"{Layout} names no board (<configuration><pcb>).");

        string type = (string?)pcb.Attribute("type") ?? "";
        if (type != "standard")
        {
            throw new InvalidDataException(
                $"The cartridge's board is \"{type}\"; only the standard board, ROM and GROMs, is supported yet.");
        }

        byte[] rom = [], groms = [];
        foreach (XElement socket in pcb.Elements("socket"))
        {
            string id = (string?)socket.Attribute("id") ?? "";
            string uses = (string?)socket.Attribute("uses") ?? "";
            byte[] dump = Dump(archive, root, uses);
            switch (id)
            {
                case "rom_socket":
                    rom = dump;
                    break;
                case "grom_socket":
                    groms = dump;
                    break;
                default:
                    throw new InvalidDataException($"The standard board has no socket \"{id}\".");
            }
        }

        try
        {
            return new Ti99Cartridge(rom, groms);
        }
        catch (ArgumentException exception)
        {
            throw new InvalidDataException(exception.Message, exception);
        }
    }

    // The bytes of the dump a resource names.
    private static byte[] Dump(ZipArchive archive, XElement root, string resource)
    {
        IEnumerable<XElement> roms = root.Element("resources")?.Elements("rom") ?? [];
        XElement rom = roms.FirstOrDefault(element => (string?)element.Attribute("id") == resource)
            ?? throw new InvalidDataException($"{Layout} has no <rom> resource \"{resource}\".");

        string file = (string?)rom.Attribute("file") ?? "";
        ZipArchiveEntry entry = archive.GetEntry(file)
            ?? throw new InvalidDataException($"The cartridge package has no {file}, which {Layout} names.");

        using Stream stream = entry.Open();
        using MemoryStream copy = new();
        stream.CopyTo(copy);
        return copy.ToArray();
    }
}
