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

    // The most bytes read of the layout and of a dump: a dump is at most the GROMs' 40 KB of space.
    private const int LayoutLimit = 0x10000;
    private const int DumpLimit = Ti99Cartridge.MaximumGroms * Chips.Tmc0430.Space;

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
    ///  than its space, or its board isn't one read yet.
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
        if (type != "standard")
        {
            throw new InvalidDataException(
                $"The cartridge's board is \"{type}\"; only the standard board, ROM and GROMs, is read so far.");
        }

        byte[]? rom = null, groms = null;
        foreach (XElement socket in pcb.Elements("socket"))
        {
            string id = Required(socket, "id");
            if (id is not ("rom_socket" or "grom_socket"))
            {
                throw new InvalidDataException($"The standard board has no socket \"{id}\".");
            }

            if ((id == "rom_socket" ? rom : groms) is not null)
            {
                throw new InvalidDataException($"{Layout} fills the socket \"{id}\" twice.");
            }

            byte[] dump = Dump(archive, root, Required(socket, "uses"));
            if (id == "rom_socket") { rom = dump; } else { groms = dump; }
        }

        return FromImages(rom ?? [], groms ?? []);
    }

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
            // Without the " (Parameter 'name')" that .NET adds to the message.
            string message = exception.ParamName is { } name
                ? exception.Message.Replace($" (Parameter '{name}')", "", StringComparison.Ordinal)
                : exception.Message;

            throw new InvalidDataException(message, exception);
        }
    }

    // The bytes of the dump a resource names.
    private static byte[] Dump(ZipArchive archive, XElement root, string resource)
    {
        IEnumerable<XElement> roms = root.Element("resources")?.Elements("rom") ?? [];
        XElement rom = roms.FirstOrDefault(element => (string?)element.Attribute("id") == resource)
            ?? throw new InvalidDataException($"{Layout} has no <rom> resource \"{resource}\".");

        string file = Required(rom, "file");
        ZipArchiveEntry entry = Entry(archive, file)
            ?? throw new InvalidDataException($"The cartridge package has no {file}, which {Layout} names.");

        return Contents(entry, DumpLimit);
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
        string what = limit == LayoutLimit ? "past what a layout needs" : "past what a cartridge holds";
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
