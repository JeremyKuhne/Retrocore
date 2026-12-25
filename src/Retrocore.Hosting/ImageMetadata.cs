// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Text;
using System.Text.Json.Nodes;
using System.Text.RegularExpressions;
using Retrocore.Media;

namespace Retrocore.Hosting;

/// <summary>
///  What an image says of itself, for a library: a WOZ's <c>META</c> and <c>INFO</c> chunks, a MOOF's <c>META</c>, a 2MG's comment and
///  creator, and the file system and volume a disk's catalog gives. It reads the image's bytes and never writes them.
/// </summary>
/// <remarks>
///  <para>
///   The metadata is a JSON object with the keys a <c>library.retrocore</c> item has, so the user's item goes over it
///   key by key: <c>title</c>, <c>subtitle</c>, <c>publisher</c>, <c>developer</c>, <c>year</c>, <c>version</c>,
///   <c>language</c>, <c>notes</c>, <c>side</c>, <c>sideName</c>, <c>copyright</c>, <c>tags</c> (a WOZ's <c>genre</c>),
///   <c>comment</c> and <c>creator</c> (a 2MG's), <c>hardware</c> (<c>machines</c>, the catalog's machine ids or ids of their form,
///   and <c>memory</c>, in KB), <c>fileSystem</c> and <c>volume</c>. A key the image does not give is left out.
///  </para>
///  <para>
///   The WOZ fields are as the WOZ 2.1 reference gives them (applesaucefdc.com/woz/reference2): <c>META</c> is UTF-8
///   rows of a key, a tab and a value, each ending in a line feed, with several values split by <c>|</c>; <c>INFO</c>
///   version 2 and later gives the compatible hardware as bits at byte 40 of the chunk and the required memory in KB at
///   byte 42. The 2MG header is as
///   <see href="https://ciderpress2.com/formatdoc/TwoIMG-notes.html">CiderPress II's 2IMG format notes</see> give it:
///   the comment's offset and length at 32 and 36, and the data's order at 12, by which the data's catalog is read.
///  </para>
/// </remarks>
internal static partial class ImageMetadata
{
    private const int SectorSize = 256;
    private const int SixteenSectorDisk = 35 * 16 * SectorSize;
    private const int ThirteenSectorDisk = 35 * 13 * SectorSize;
    private const int CatalogTrack = 17;

    // The machine ids of the WOZ machines, by META's requires_machine and by INFO's bits, in the same order: the
    // catalog's, and for the IIc, the IIc Plus and the IIgs, which the catalog does not have, ids of the same form, so
    // an image that runs only on them is not offered to a machine of the catalog.
    private static readonly (string Woz, string Machine)[] s_machines =
    [
        ("2", "apple2-ii"),
        ("2+", "apple2-iiplus"),
        ("2e", "apple2-iie"),
        ("2c", "apple2-iic"),
        ("2e+", "apple2-iie-enhanced"),
        ("2gs", "apple2-iigs"),
        ("2c+", "apple2-iicplus"),
        ("3", "apple3"),
        ("3+", "apple3-plus"),
    ];

    /// <summary>
    ///  Reads what an image says of itself.
    /// </summary>
    /// <param name="extension">
    ///  The image's extension, such as <c>.woz</c>, which says the order of a sector image.
    /// </param>
    /// <param name="image">The image's bytes.</param>
    /// <returns>The metadata, empty when the image says nothing this reads.</returns>
    internal static JsonObject Read(string extension, byte[] image)
    {
        JsonObject metadata = [];
        try
        {
            if (image.Length >= 12 && (image.AsSpan(0, 4).SequenceEqual("WOZ2"u8) || image.AsSpan(0, 4).SequenceEqual("WOZ1"u8)))
            {
                ReadWoz(image, metadata);
            }
            else if (RecordedDisk35.IsImage(image))
            {
                ReadMoof(image, metadata);
            }
            else if (TwoImgContainer.IsTwoImg(image))
            {
                ReadTwoImg(image, metadata);
            }
            else
            {
                string kind = extension.TrimStart('.').ToLowerInvariant();
                if (kind == "nib")
                {
                    ReadCatalog(NibImage.Read(image), metadata);
                }
                else if (kind is "dsk" or "do" or "po" or "d13" or "hdv")
                {
                    ReadCatalog(image, proDosOrder: kind is "po" or "hdv", metadata);
                }
            }
        }
        catch (Exception exception) when (exception is InvalidDataException or NotSupportedException or ArgumentException or IndexOutOfRangeException)
        {
            // An image that does not read as its kind says what it said before it stopped reading, and no more.
        }

        return metadata;
    }

    /// <summary>
    ///  Gets the machine id of a machine a WOZ names in its <c>META</c> chunk, such as <c>2e+</c>.
    /// </summary>
    /// <param name="woz">The WOZ machine.</param>
    /// <returns>
    ///  Its machine id: the catalog's, or one of the same form for a machine the catalog does not have; null for one the
    ///  WOZ reference does not name.
    /// </returns>
    internal static string? MachineOf(string woz)
    {
        foreach ((string name, string machine) in s_machines)
        {
            if (name == woz) { return machine; }
        }

        return null;
    }

    // A WOZ's INFO and META chunks, and the catalog of its disk's sectors.
    private static void ReadWoz(byte[] image, JsonObject metadata)
    {
        ReadOnlySpan<byte> info = default;
        ReadOnlySpan<byte> meta = default;
        for (int offset = 12; image.Length - offset >= 8;)
        {
            uint id = BinaryPrimitives.ReadUInt32LittleEndian(image.AsSpan(offset));
            uint length = BinaryPrimitives.ReadUInt32LittleEndian(image.AsSpan(offset + 4));
            if (length > image.Length - offset - 8) { break; }
            ReadOnlySpan<byte> chunk = image.AsSpan(offset + 8, (int)length);
            if (id == 0x4F464E49) { info = chunk; }
            if (id == 0x4154454D) { meta = chunk; }
            offset += 8 + (int)length;
        }

        if (!meta.IsEmpty) { ReadMeta(meta, metadata); }
        if (info.Length >= 60)
        {
            // Version 2 and later: the machines it runs on and the memory it needs, unless META said.
            if (info[0] >= 2)
            {
                int bits = BinaryPrimitives.ReadUInt16LittleEndian(info[40..]);
                List<string> machines = [];
                for (int bit = 0; bit < s_machines.Length; bit++)
                {
                    if ((bits & (1 << bit)) != 0) { machines.Add(s_machines[bit].Machine); }
                }

                int memory = BinaryPrimitives.ReadUInt16LittleEndian(info[42..]);
                Hardware(metadata, machines, memory == 0 ? null : memory, overwrite: false);
            }

            // The disk's sectors, read as a drive would, for its catalog.
            if (info[1] is 1 or 2)
            {
                try
                {
                    if (info[1] == 1)
                    {
                        ReadCatalog(WozDisk.Load(image), metadata);
                    }
                    else
                    {
                        ReadCatalog(RecordedSectors35.Read(RecordedDisk35.Load(image)).Data, proDosOrder: true, metadata);
                    }
                }
                catch (Exception exception) when (exception is InvalidDataException or NotSupportedException)
                {
                    // A disk whose tracks do not read as sectors, as a protected one, has no catalog to read.
                }
            }
        }
    }

    // A MOOF's META chunk.
    private static void ReadMoof(byte[] image, JsonObject metadata)
    {
        for (int offset = 12; image.Length - offset >= 8;)
        {
            uint length = BinaryPrimitives.ReadUInt32LittleEndian(image.AsSpan(offset + 4));
            if (length > image.Length - offset - 8) { break; }
            if (image.AsSpan(offset, 4).SequenceEqual("META"u8))
            {
                ReadMeta(image.AsSpan(offset + 8, (int)length), metadata);
            }

            offset += 8 + (int)length;
        }
    }

    // META's rows: a key, a tab and a value.
    private static void ReadMeta(ReadOnlySpan<byte> meta, JsonObject metadata)
    {
        string text = Encoding.UTF8.GetString(meta);
        foreach (string row in text.Split('\n'))
        {
            int tab = row.IndexOf('\t');
            if (tab <= 0) { continue; }
            string key = row[..tab];
            string value = row[(tab + 1)..].TrimEnd('\r').Trim();
            if (value.Length == 0) { continue; }
            switch (key)
            {
                case "title" or "subtitle" or "publisher" or "version" or "language" or "notes" or "side":
                    metadata[key] = value;
                    break;
                case "side_name" or "disk_name":
                    metadata["sideName"] = value;
                    break;
                case "developer":
                    metadata[key] = value.Replace("|", ", ", StringComparison.Ordinal);
                    break;
                case "copyright":
                    metadata[key] = value;
                    if (YearOf(value) is { } year) { metadata["year"] = year; }
                    break;
                case "disk_number":
                    metadata["side"] = value;
                    break;
                case "requires_machine":
                    List<string> machines = [.. value.Split('|').Select(machine => MachineOf(machine.Trim())).OfType<string>()];
                    Hardware(metadata, machines, memory: null, overwrite: true);
                    break;
                case "genre":
                    // Not one of the WOZ reference's keys, but the one WOZ-A-Day's images give, which is a tag.
                    metadata["tags"] = new JsonArray([.. value.Split('|').Select(tag => tag.Trim()).Where(tag => tag.Length != 0).Select(tag => (JsonNode)tag)]);
                    break;
                case "requires_ram":
                    Hardware(metadata, [], MemoryOf(value), overwrite: true);
                    break;
            }
        }
    }

    // A 2MG's comment and creator, and its data's catalog.
    private static void ReadTwoImg(byte[] image, JsonObject metadata)
    {
        ReadOnlySpan<byte> header = image;
        string creator = Encoding.ASCII.GetString(header.Slice(4, 4)).Trim('\0', ' ', '\r', '\n', '\t');
        if (creator.Length != 0) { metadata["creator"] = creator; }
        long commentOffset = BinaryPrimitives.ReadUInt32LittleEndian(header[32..]);
        long commentLength = BinaryPrimitives.ReadUInt32LittleEndian(header[36..]);
        if (commentOffset != 0 && commentLength != 0 && commentOffset <= image.Length && commentLength <= image.Length - commentOffset)
        {
            string comment = Text(image.AsSpan((int)commentOffset, (int)commentLength)).Trim('\0', ' ', '\r', '\n', '\t');
            if (comment.Length != 0) { metadata["comment"] = comment; }
        }

        byte[] data = TwoImgContainer.Data(image, out bool proDosOrder).ToArray();
        ReadCatalog(data, proDosOrder, metadata);
    }

    // The catalog of the sectors on a Disk II disk's tracks, 13 or 16 to each.
    private static void ReadCatalog(WozDisk disk, JsonObject metadata)
    {
        SectorImage sixteen = SectorDiskReader.Decode(disk, proDosOrder: false);
        SectorImage thirteen = SectorDiskReader.DecodeThirteenSector(disk);
        (byte[] sectors, int length) = thirteen.SectorsRead > sixteen.SectorsRead
            ? (thirteen.Bytes, ThirteenSectorDisk)
            : (sixteen.Bytes, SixteenSectorDisk);

        if (sectors.Length >= length) { ReadCatalog(sectors[..length], proDosOrder: false, metadata); }
    }

    // A disk's file system and volume: DOS 3.3 or 3.2 by its VTOC, ProDOS (or SOS) by its volume directory, or Pascal.
    private static void ReadCatalog(byte[] image, bool proDosOrder, JsonObject metadata)
    {
        if (image.Length is SixteenSectorDisk or ThirteenSectorDisk && DosVolume(image) is { } dos)
        {
            metadata["fileSystem"] = image.Length == ThirteenSectorDisk ? "DOS 3.2" : "DOS 3.3";
            metadata["volume"] = dos.ToString(System.Globalization.CultureInfo.InvariantCulture);
            return;
        }

        if (image.Length == ThirteenSectorDisk) { return; }
        // A 140K disk is tried in the order its extension says, then the other, as a .dsk may hold either; a block image
        // of another size is in ProDOS order only.
        bool[] orders = image.Length == SixteenSectorDisk ? [proDosOrder, !proDosOrder] : proDosOrder ? [true] : [];
        foreach (bool order in orders)
        {
            try
            {
                SosVolume volume = image.Length == SixteenSectorDisk ? SosVolume.Read(image, order) : SosVolume.ReadBlocks(image);
                if (IsVolumeName(volume.Name))
                {
                    // As ProDosVolume tells them apart: by SOS 1.0's 12 entries a directory block, or the kernel.
                    bool sos = volume.Block(2)[0x24] == 12 || volume.Files.Any(
                        file => file.Name.Equals("SOS.KERNEL", StringComparison.OrdinalIgnoreCase));

                    metadata["fileSystem"] = sos ? "SOS" : "ProDOS";
                    metadata["volume"] = volume.Name;
                    return;
                }
            }
            catch (Exception exception) when (exception is InvalidDataException or ArgumentException or IndexOutOfRangeException)
            {
                // Not a ProDOS volume in this order: a block 2 that only looks like a volume header can give lengths
                // that run past its block.
            }

            if (image.Length == SixteenSectorDisk && PascalVolume.IsPascalVolume(image, order))
            {
                metadata["fileSystem"] = "Pascal";
                metadata["volume"] = PascalVolume.Read(image, order).Name;
                return;
            }
        }
    }

    // A DOS disk's volume number, from its VTOC at track 17, sector 0, which is at one place in both sector orders;
    // null when the sector is not a VTOC of the disk's shape.
    private static int? DosVolume(byte[] image)
    {
        int sectors = image.Length == SixteenSectorDisk ? 16 : 13;
        ReadOnlySpan<byte> vtoc = image.AsSpan(CatalogTrack * sectors * SectorSize, SectorSize);
        bool shaped = vtoc[1] is > 0 and < 35
            && vtoc[2] < sectors
            && vtoc[0x27] == 122
            && vtoc[0x34] == 35
            && vtoc[0x35] == sectors
            && vtoc[0x36] == 0
            && vtoc[0x37] == 1;

        return shaped ? vtoc[6] : null;
    }

    // A ProDOS or SOS volume's name: 1 to 15 letters, digits and periods, starting with a letter.
    private static bool IsVolumeName(string name) =>
        name.Length is > 0 and <= 15 && char.IsAsciiLetterUpper(name[0]) && name.All(c => char.IsAsciiLetterUpper(c) || char.IsAsciiDigit(c) || c == '.');

    // The hardware an image needs: machines it runs on and the memory, in KB; what is there already stays unless asked.
    private static void Hardware(JsonObject metadata, List<string> machines, int? memory, bool overwrite)
    {
        JsonObject hardware = metadata["hardware"] as JsonObject ?? [];
        if (machines.Count != 0 && (overwrite || hardware["machines"] is null))
        {
            hardware["machines"] = new JsonArray([.. machines.Distinct().Select(machine => (JsonNode)machine)]);
        }

        if (memory is { } kilobytes && (overwrite || hardware["memory"] is null)) { hardware["memory"] = kilobytes; }
        if (hardware.Count != 0) { metadata["hardware"] = hardware; }
    }

    // META's requires_ram in KB: 48K, 1M, 1.25M or 1.5M+; null for Unknown or anything else.
    private static int? MemoryOf(string value)
    {
        Match match = Memory().Match(value);
        if (!match.Success) { return null; }
        double amount = double.Parse(match.Groups[1].Value, System.Globalization.CultureInfo.InvariantCulture);
        return (int)(match.Groups[2].Value.Equals("M", StringComparison.OrdinalIgnoreCase) ? amount * 1024 : amount);
    }

    // The first year in a copyright, as 1983 in "1983 Brøderbund".
    private static int? YearOf(string copyright) =>
        Year().Match(copyright) is { Success: true } match
            ? int.Parse(match.Value, System.Globalization.CultureInfo.InvariantCulture)
            : null;

    // A 2MG comment, which its format leaves without an encoding: UTF-8 when it is, else Latin-1.
    private static string Text(ReadOnlySpan<byte> bytes)
    {
        try
        {
            return new UTF8Encoding(encoderShouldEmitUTF8Identifier: false, throwOnInvalidBytes: true).GetString(bytes);
        }
        catch (DecoderFallbackException)
        {
            return Encoding.Latin1.GetString(bytes);
        }
    }

    [GeneratedRegex(@"^\s*(\d+(?:\.\d+)?)\s*([KM])\+?\s*$", RegexOptions.IgnoreCase)]
    private static partial Regex Memory();

    [GeneratedRegex(@"\b(19[4-9]\d|20\d\d)\b")]
    private static partial Regex Year();
}
