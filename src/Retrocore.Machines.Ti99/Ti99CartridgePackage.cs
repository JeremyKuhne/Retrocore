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
///   <c>paged</c> board adds the second bank's ROM (<c>rom2_socket</c>).
///  </para>
///  <para>
///   Only the standard and paged boards are read so far; the others (<c>minimem</c> and the rest) are refused.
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
        bool paged = type == "paged";
        if (type != "standard" && !paged)
        {
            throw new InvalidDataException(
                $"The cartridge's board is \"{type}\"; only the standard and paged boards are read so far.");
        }

        byte[]? rom = null, rom2 = null, groms = null;
        foreach (XElement socket in pcb.Elements("socket"))
        {
            string id = Required(socket, "id");
            ref byte[]? slot = ref Socket(id, ref rom, ref rom2, ref groms, paged);
            if (slot is not null)
            {
                throw new InvalidDataException($"{Layout} fills the socket \"{id}\" twice.");
            }

            slot = Dump(archive, root, Required(socket, "uses"));
        }

        return paged ? FromImages(rom ?? [], rom2 ?? [], groms ?? []) : FromImages(rom ?? [], groms ?? []);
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
        ref byte[]? rom,
        ref byte[]? rom2,
        ref byte[]? groms,
        bool paged)
    {
        switch (id)
        {
            case "rom_socket":
                return ref rom;
            case "grom_socket":
                return ref groms;
            case "rom2_socket" when paged:
                return ref rom2;
            default:
                throw new InvalidDataException($"The {(paged ? "paged" : "standard")} board has no socket \"{id}\".");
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
