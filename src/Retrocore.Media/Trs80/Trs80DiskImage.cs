// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Commodore;
using Retrocore.Media.Floppy;

namespace Retrocore.Media.Trs80;

/// <summary>
///  Reads a TRS-80 disk image in whichever format it is: JV1, JV3, DMK, IMD, Teledisk (TD0) or a flux image
///  (<see cref="FluxImage"/>); or a Color Computer's or a Dragon's, JVC, VDK or DMK.
/// </summary>
public static class Trs80DiskImage
{
    /// <summary>
    ///  Reads an image, by its extension where that names a format, and otherwise by its contents.
    /// </summary>
    /// <param name="image">The file's bytes.</param>
    /// <param name="extension">The file's extension, such as <c>.dsk</c>.</param>
    /// <returns>The disk and its format's name.</returns>
    /// <exception cref="InvalidDataException">The image is not in the format it appears to be.</exception>
    public static (FloppyDisk Disk, string Format) Read(ReadOnlySpan<byte> image, string? extension)
    {
        if (FluxImage.Find(image, extension) is { } flux)
        {
            return (FluxImage.Decode(image.ToArray(), flux).Disk, flux);
        }

        string format = (extension ?? "").ToLowerInvariant() switch
        {
            ".jv3" => "JV3",
            ".jv1" => "JV1",
            ".dmk" => "DMK",
            ".imd" => "IMD",
            ".td0" => "TD0",
            _ => Detect(image)
        };

        FloppyDisk disk = format switch
        {
            "JV3" => Jv3Format.Read(image),
            "DMK" => DmkFormat.Read(image),
            "IMD" => ImdFormat.Read(image),
            "TD0" => TelediskFormat.Read(image),
            _ => Jv1Format.Read(image)
        };

        return (disk, format);
    }

    /// <summary>
    ///  Reads a Color Computer or Dragon disk image: VDK by its extension or its header, DMK by its extension or a
    ///  header whose tracks are the whole file, and JVC otherwise, as a <c>.dsk</c> file may be any.
    /// </summary>
    /// <param name="image">The file's bytes.</param>
    /// <param name="extension">The file's extension, such as <c>.dsk</c>.</param>
    /// <returns>The disk and its format's name, <c>JVC</c>, <c>VDK</c> or <c>DMK</c>.</returns>
    /// <exception cref="InvalidDataException">The image is not in the format it appears to be.</exception>
    public static (FloppyDisk Disk, string Format) ReadCoco(ReadOnlySpan<byte> image, string? extension)
    {
        if (string.Equals(extension, ".vdk", StringComparison.OrdinalIgnoreCase) || VdkFormat.IsVdk(image))
        {
            return (VdkFormat.Read(image), VdkFormat.Name);
        }

        bool dmk = string.Equals(extension, ".dmk", StringComparison.OrdinalIgnoreCase)
            || (DmkFormat.IsDmk(image) && DmkFormat.ImageLength(image) == image.Length);

        return dmk ? (DmkFormat.Read(image), "DMK") : (JvcFormat.Read(image), "JVC");
    }

    /// <summary>
    ///  Reads a Kaypro disk image: IMD or DMK by its extension or signature, and a raw image (<see cref="KayproFormat"/>)
    ///  otherwise, as an <c>.img</c> or <c>.dsk</c> file is.
    /// </summary>
    /// <param name="image">The file's bytes.</param>
    /// <param name="extension">The file's extension, such as <c>.img</c>.</param>
    /// <returns>The disk and its format's name, <c>IMG</c>, <c>IMD</c> or <c>DMK</c>.</returns>
    /// <exception cref="InvalidDataException">The image is not in the format it appears to be.</exception>
    public static (FloppyDisk Disk, string Format) ReadKaypro(ReadOnlySpan<byte> image, string? extension)
    {
        if (string.Equals(extension, ".imd", StringComparison.OrdinalIgnoreCase) || ImdFormat.IsImd(image))
        {
            return (ImdFormat.Read(image), "IMD");
        }

        bool dmk = string.Equals(extension, ".dmk", StringComparison.OrdinalIgnoreCase)
            || (!KayproFormat.IsImage(image.Length) && DmkFormat.IsDmk(image) && DmkFormat.ImageLength(image) == image.Length);

        return dmk ? (DmkFormat.Read(image), "DMK") : (KayproFormat.Read(image), "IMG");
    }

    /// <summary>
    ///  Reads a Coleco Adam disk image: IMD or DMK by its extension or signature, and a raw image
    ///  (<see cref="AdamDiskFormat"/>) otherwise, as a <c>.dsk</c> file is.
    /// </summary>
    /// <param name="image">The file's bytes.</param>
    /// <param name="extension">The file's extension, such as <c>.dsk</c>.</param>
    /// <returns>The disk and its format's name, <c>ADAM</c>, <c>IMD</c> or <c>DMK</c>.</returns>
    /// <exception cref="InvalidDataException">The image is not in the format it appears to be.</exception>
    public static (FloppyDisk Disk, string Format) ReadAdam(ReadOnlySpan<byte> image, string? extension)
    {
        if (string.Equals(extension, ".imd", StringComparison.OrdinalIgnoreCase) || ImdFormat.IsImd(image))
        {
            return (ImdFormat.Read(image), "IMD");
        }

        bool dmk = string.Equals(extension, ".dmk", StringComparison.OrdinalIgnoreCase)
            || (!AdamDiskFormat.IsImage(image.Length)
                && DmkFormat.IsDmk(image)
                && DmkFormat.ImageLength(image) == image.Length);

        return dmk ? (DmkFormat.Read(image), "DMK") : (AdamDiskFormat.Read(image), AdamDiskFormat.Name);
    }

    /// <summary>
    ///  Reads a TI-99/4A disk image: DMK by its extension or, at a length no sector dump has, a header whose tracks
    ///  are the whole file, and a sector dump (<see cref="Ti99DiskFormat"/>) otherwise, as a <c>.dsk</c> file is.
    /// </summary>
    /// <param name="image">The file's bytes.</param>
    /// <param name="extension">The file's extension, such as <c>.dsk</c>.</param>
    /// <returns>The disk and its format's name, <c>TI99</c> or <c>DMK</c>.</returns>
    /// <exception cref="InvalidDataException">The image is not in the format it appears to be.</exception>
    public static (FloppyDisk Disk, string Format) ReadTi99(ReadOnlySpan<byte> image, string? extension)
    {
        bool dmk = string.Equals(extension, ".dmk", StringComparison.OrdinalIgnoreCase)
            || (!Ti99DiskFormat.IsImage(image.Length)
                && DmkFormat.IsDmk(image)
                && DmkFormat.ImageLength(image) == image.Length);

        return dmk ? (DmkFormat.Read(image), "DMK") : (Ti99DiskFormat.Read(image), Ti99DiskFormat.Name);
    }

    /// <summary>
    ///  Reads an Atari ST disk image: MSA, STX, IPF, IMD or DMK by its extension, MSA, STX or IPF by its signature, and
    ///  the disk's sectors (<see cref="StDiskFormat"/>) otherwise, as an <c>.st</c> file is.
    /// </summary>
    /// <param name="image">The file's bytes.</param>
    /// <param name="extension">The file's extension, such as <c>.st</c>.</param>
    /// <returns>
    ///  The disk and its format's name, <c>ST</c>, <c>MSA</c>, <c>STX</c>, <c>IPF</c>, <c>IMD</c> or <c>DMK</c>.
    /// </returns>
    /// <exception cref="InvalidDataException">The image is not in the format it appears to be.</exception>
    public static (FloppyDisk Disk, string Format) ReadAtariSt(ReadOnlySpan<byte> image, string? extension) =>
        (extension ?? "").ToLowerInvariant() switch
        {
            ".imd" => (ImdFormat.Read(image), "IMD"),
            ".dmk" => (DmkFormat.Read(image), "DMK"),
            ".msa" => (MsaFormat.Read(image), MsaFormat.Name),
            ".stx" => (StxFormat.Read(image), StxFormat.Name),
            ".ipf" => (IpfFormat.Read(image), IpfFormat.Name),
            _ when StxFormat.IsStx(image) && !StDiskFormat.IsImage(image) => (StxFormat.Read(image), StxFormat.Name),
            _ when IpfFormat.IsIpf(image) => (IpfFormat.Read(image), IpfFormat.Name),
            _ when MsaFormat.IsMsa(image) && !StDiskFormat.IsImage(image) => (MsaFormat.Read(image), MsaFormat.Name),
            _ => (StDiskFormat.Read(image), StDiskFormat.Name)
        };

    /// <summary>
    ///  Reads an MSX disk image: IMD or DMK by its extension, and otherwise the disk's sectors, as a <c>.dsk</c> file
    ///  is, which are laid out as an Atari ST's are (<see cref="StDiskFormat"/>).
    /// </summary>
    /// <param name="image">The file's bytes.</param>
    /// <param name="extension">The file's extension, such as <c>.dsk</c>.</param>
    /// <returns>The disk and its format's name, <c>ST</c>, <c>IMD</c> or <c>DMK</c>.</returns>
    /// <exception cref="InvalidDataException">The image is not in the format it appears to be.</exception>
    public static (FloppyDisk Disk, string Format) ReadMsx(ReadOnlySpan<byte> image, string? extension) =>
        (extension ?? "").ToLowerInvariant() switch
        {
            ".imd" => (ImdFormat.Read(image), "IMD"),
            ".dmk" => (DmkFormat.Read(image), "DMK"),
            _ when !StDiskFormat.IsImage(image) => throw new InvalidDataException(
                $"An MSX disk image holds whole tracks of 512-byte sectors, 180K to 720K, and {image.Length:N0} bytes are "
                    + "no such disk."),
            _ => (StDiskFormat.Read(image), StDiskFormat.Name)
        };

    /// <summary>
    ///  Reads an IBM PC's disk image: IMD or DMK by its extension, IMD or Teledisk by its signature, and the disk's
    ///  sectors (<see cref="PcDiskFormat"/>) otherwise, as an <c>.img</c> file is.
    /// </summary>
    /// <param name="image">The file's bytes.</param>
    /// <param name="extension">The file's extension, such as <c>.img</c>.</param>
    /// <returns>The disk and its format's name, <c>PC</c>, <c>IMD</c>, <c>TD0</c> or <c>DMK</c>.</returns>
    /// <exception cref="InvalidDataException">The image is not in the format it appears to be.</exception>
    public static (FloppyDisk Disk, string Format) ReadPc(ReadOnlySpan<byte> image, string? extension) =>
        (extension ?? "").ToLowerInvariant() switch
        {
            ".imd" => (ImdFormat.Read(image), "IMD"),
            ".dmk" => (DmkFormat.Read(image), "DMK"),
            _ when ImdFormat.IsImd(image) => (ImdFormat.Read(image), "IMD"),
            _ when TelediskFormat.IsTeledisk(image) && !PcDiskFormat.IsImage(image) => (TelediskFormat.Read(image), "TD0"),
            _ => (PcDiskFormat.Read(image), PcDiskFormat.Name)
        };

    /// <summary>
    ///  Reads a Commodore 1581's disk image: IMD or DMK by its extension, or else a D81's sectors
    ///  (<see cref="D81Format"/>).
    /// </summary>
    /// <param name="image">The file's bytes.</param>
    /// <param name="extension">The file's extension, such as <c>.d81</c>.</param>
    /// <returns>The disk and its format's name, <c>D81</c>, <c>IMD</c> or <c>DMK</c>.</returns>
    /// <exception cref="InvalidDataException">The image is not in the format it appears to be.</exception>
    public static (FloppyDisk Disk, string Format) Read1581(ReadOnlySpan<byte> image, string? extension) =>
        (extension ?? "").ToLowerInvariant() switch
        {
            ".imd" => (ImdFormat.Read(image), "IMD"),
            ".dmk" => (DmkFormat.Read(image), "DMK"),
            _ when ImdFormat.IsImd(image) => (ImdFormat.Read(image), "IMD"),
            _ => (D81Format.Read(image), D81Format.Name)
        };

    /// <summary>
    ///  Reads a Spectrum +3's or an Amstrad CPC's disk image: IMD or DMK by its extension, or else a CPC emulator's
    ///  (<see cref="CpcDskFormat"/>), as a <c>.dsk</c> file is, IPF or IMD by its signature.
    /// </summary>
    /// <param name="image">The file's bytes.</param>
    /// <param name="extension">The file's extension, such as <c>.dsk</c>.</param>
    /// <returns>The disk and its format's name, <c>EDSK</c>, <c>IPF</c>, <c>IMD</c> or <c>DMK</c>.</returns>
    /// <exception cref="InvalidDataException">The image is not in the format it appears to be, or in none.</exception>
    public static (FloppyDisk Disk, string Format) ReadSpectrum(ReadOnlySpan<byte> image, string? extension) =>
        (extension ?? "").ToLowerInvariant() switch
        {
            ".imd" => (ImdFormat.Read(image), "IMD"),
            ".dmk" => (DmkFormat.Read(image), "DMK"),
            _ when CpcDskFormat.IsImage(image) => (CpcDskFormat.Read(image), CpcDskFormat.Name),
            _ when IpfFormat.IsIpf(image) => (IpfFormat.Read(image), IpfFormat.Name),
            _ when ImdFormat.IsImd(image) => (ImdFormat.Read(image), "IMD"),
            _ => throw new InvalidDataException("A Spectrum +3's or an Amstrad CPC's disk image is a CPC .dsk, IPF, IMD, DMK, HFE or flux file.")
        };

    /// <summary>
    ///  Reads an IMSAI's 8-inch disk image: IMD and DMK by their extensions, a file of the length of a disk's sectors
    ///  (<see cref="Ibm3740Format"/>) as those, and then IMD and Teledisk by their signatures.
    /// </summary>
    /// <param name="image">The file's bytes.</param>
    /// <param name="extension">The file's extension, such as <c>.dsk</c>.</param>
    /// <returns>The disk and its format's name, <c>3740</c>, <c>IMD</c>, <c>TD0</c> or <c>DMK</c>.</returns>
    /// <exception cref="InvalidDataException">The image is not in the format it appears to be.</exception>
    public static (FloppyDisk Disk, string Format) ReadIbm3740(ReadOnlySpan<byte> image, string? extension) =>
        (extension ?? "").ToLowerInvariant() switch
        {
            ".imd" => (ImdFormat.Read(image), "IMD"),
            ".dmk" => (DmkFormat.Read(image), "DMK"),
            _ when Ibm3740Format.IsImage(image.Length) => (Ibm3740Format.Read(image), Ibm3740Format.Name),
            _ when ImdFormat.IsImd(image) => (ImdFormat.Read(image), "IMD"),
            _ when TelediskFormat.IsTeledisk(image) => (TelediskFormat.Read(image), "TD0"),
            _ => (Ibm3740Format.Read(image), Ibm3740Format.Name)
        };

    // IMD has a signature, Teledisk one with a CRC, JV3 a table whose sectors fit the file, and DMK a header whose
    // tracks are the whole file. JV1 is any whole number of 256-byte sectors, a last track cut short included. A DMK
    // image with more after its tracks comes last, as JV1's sector data can pass for its loose header.
    private static string Detect(ReadOnlySpan<byte> image)
    {
        if (ImdFormat.IsImd(image)) { return "IMD"; }
        if (TelediskFormat.IsTeledisk(image)) { return "TD0"; }
        if (Jv3Format.IsJv3(image)) { return "JV3"; }
        if (DmkFormat.IsDmk(image) && DmkFormat.ImageLength(image) == image.Length) { return "DMK"; }
        if (image.Length != 0 && image.Length % Jv1Format.SectorSize == 0) { return "JV1"; }
        return DmkFormat.IsDmk(image) ? "DMK" : "JV3";
    }
}
