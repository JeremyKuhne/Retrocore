// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Atari;

/// <summary>
///  An Atari's ROMs. The 400 and 800's operating system is 10 KB: the floating point package at <c>$D800-$DFFF</c> and
///  the OS at <c>$E000-$FFFF</c>, the character set in its first 1 KB. The XL and XE's is 16 KB, <c>$C000-$FFFF</c>, with
///  the built-in Atari BASIC beside it.
/// </summary>
public sealed class AtariRoms
{
    /// <summary>
    ///  The size of the 400 and 800's OS image, floating point package included.
    /// </summary>
    public const int Size = 0x2800;

    /// <summary>
    ///  The address the 400 and 800's image starts at.
    /// </summary>
    public const ushort Base = 0xD800;

    /// <summary>
    ///  The size of the XL and XE's OS image, <c>$C000-$FFFF</c>: the floating point package at <c>$D800</c>, and the
    ///  self-test at <c>$D000</c>, which the CPU sees at <c>$5000</c>.
    /// </summary>
    public const int XlSize = 0x4000;

    /// <summary>
    ///  The size of the built-in Atari BASIC.
    /// </summary>
    public const int BasicSize = 0x2000;

    private readonly byte[] _image;
    private readonly byte[] _diskDrive;
    private readonly byte[] _basic;

    /// <summary>
    ///  Constructs the ROMs from the OS's image in address order.
    /// </summary>
    /// <param name="image">
    ///  The 400 and 800's 10 KB, the floating point package and then the OS, or the XL and XE's 16 KB.
    /// </param>
    /// <param name="diskDrive">The 810's 2 KB firmware, or empty for none.</param>
    /// <param name="basic">The XL and XE's built-in 8 KB Atari BASIC, or empty for none.</param>
    /// <exception cref="ArgumentException">
    ///  The image isn't 10,240 or 16,384 bytes, the firmware isn't 2 KB or the BASIC isn't 8 KB.
    /// </exception>
    public AtariRoms(ReadOnlySpan<byte> image, ReadOnlySpan<byte> diskDrive = default, ReadOnlySpan<byte> basic = default)
    {
        if (image.Length is not (Size or XlSize))
        {
            throw new ArgumentException("The OS image is 10,240 bytes, or 16,384 for the XL and XE.", nameof(image));
        }

        if (!basic.IsEmpty && basic.Length != BasicSize)
        {
            throw new ArgumentException("The built-in BASIC is 8 KB.", nameof(basic));
        }

        if (!diskDrive.IsEmpty && diskDrive.Length != Atari810.RomSize)
        {
            throw new ArgumentException("The 810's firmware is 2 KB.", nameof(diskDrive));
        }

        _image = image.ToArray();
        _diskDrive = diskDrive.ToArray();
        _basic = basic.ToArray();
    }

    /// <summary>
    ///  Gets whether the OS is the XL and XE's.
    /// </summary>
    public bool IsXl => _image.Length == XlSize;

    /// <summary>
    ///  Gets the XL and XE's built-in Atari BASIC, or empty if there is none.
    /// </summary>
    public ReadOnlySpan<byte> Basic => _basic;

    /// <summary>
    ///  Gets the image, <c>$D800-$FFFF</c>, or <c>$C000-$FFFF</c> for the XL and XE.
    /// </summary>
    public ReadOnlySpan<byte> Image => _image;

    /// <summary>
    ///  Gets the 810's firmware, or empty if there is none.
    /// </summary>
    public ReadOnlySpan<byte> DiskDrive => _diskDrive;

    /// <summary>
    ///  Loads the three chips from a folder holding MAME's <c>a800</c> or <c>a800pal</c> set, unzipped.
    /// </summary>
    /// <param name="directory">The folder.</param>
    /// <param name="revision">
    ///  The OS revision: <c>'B'</c> (the NTSC 400/800's last, the default) or <c>'A'</c>. A folder with the PAL chips
    ///  (<c>co15199.rom</c>, <c>co15299.rom</c>) loads those whatever the revision.
    /// </param>
    /// <param name="diskDriveDirectory">
    ///  The folder holding MAME's <c>atari810</c> set, unzipped, for the 810's firmware: by default an
    ///  <c>atari810</c> folder beside <paramref name="directory"/>, or <paramref name="directory"/> itself. With no
    ///  firmware, the machine's disk drives must work at the command level
    ///  (<see cref="AtariDiskDriveKind.CommandLevel"/>).
    /// </param>
    /// <returns>The ROMs.</returns>
    /// <exception cref="FileNotFoundException">A chip is missing.</exception>
    /// <exception cref="InvalidDataException">
    ///  The OS's or the floating point package's chip is the wrong size.
    /// </exception>
    /// <exception cref="ArgumentException">The 810's firmware is not 2 KB.</exception>
    public static AtariRoms LoadFromDirectory(string directory, char revision = 'B', string? diskDriveDirectory = null)
    {
        byte[] image = LoadImageFromDirectory(directory, revision);
        string beside = Path.Join(Path.GetDirectoryName(Path.TrimEndingDirectorySeparator(Path.GetFullPath(directory))), "atari810");
        byte[]? drive = Atari810Firmware.LoadFromDirectory(diskDriveDirectory ?? beside)
            ?? Atari810Firmware.LoadFromDirectory(directory);

        return new(image, drive);
    }

    /// <summary>
    ///  Loads the OS's and the floating point package's chips from a folder holding MAME's <c>a800</c> or
    ///  <c>a800pal</c> set, unzipped, as <see cref="LoadFromDirectory"/> does, without the 810's firmware.
    /// </summary>
    /// <param name="directory">The folder.</param>
    /// <param name="revision">
    ///  The OS revision, <c>'B'</c> or <c>'A'</c>; a folder with the PAL chips loads those whatever the revision.
    /// </param>
    /// <returns>The image, <c>$D800-$FFFF</c>.</returns>
    /// <exception cref="FileNotFoundException">A chip is missing.</exception>
    /// <exception cref="InvalidDataException">A chip is the wrong size.</exception>
    public static byte[] LoadImageFromDirectory(string directory, char revision = 'B')
    {
        ArgumentNullException.ThrowIfNull(directory);
        string fp = Path.Join(directory, "co12399b.rom");
        string pal = Path.Join(directory, "co15199.rom");
        string[] os = File.Exists(pal)
            ? [pal, Path.Join(directory, "co15299.rom")]
            : char.ToUpperInvariant(revision) == 'A'
                ? [Path.Join(directory, "co12499a.rom"), Path.Join(directory, "co14599a.rom")]
                : [Path.Join(directory, "co12499b.rom"), Path.Join(directory, "co14599b.rom")];

        byte[] image = new byte[Size];
        Chip(fp, 0x0800).CopyTo(image, 0);
        Chip(os[0], 0x1000).CopyTo(image, 0x0800);
        Chip(os[1], 0x1000).CopyTo(image, 0x1800);
        return image;

        static byte[] Chip(string path, int size)
        {
            byte[] chip = File.ReadAllBytes(path);
            return chip.Length == size
                ? chip
                : throw new InvalidDataException($"{Path.GetFileName(path)} is {chip.Length} bytes, not {size}.");
        }
    }

    /// <summary>
    ///  Loads an XL's or XE's chips from a folder holding MAME's set for it, unzipped: <c>a600xl</c>, <c>a800xl</c>,
    ///  <c>a65xe</c>, <c>a130xe</c>, <c>a800xe</c> or <c>a1200xl</c>.
    /// </summary>
    /// <param name="directory">The folder.</param>
    /// <param name="diskDriveDirectory">
    ///  The folder holding the 810's firmware, as <see cref="LoadFromDirectory"/> takes it.
    /// </param>
    /// <returns>The ROMs; a folder with no BASIC, as the 1200XL's, gives none.</returns>
    /// <exception cref="FileNotFoundException">The OS is missing.</exception>
    /// <exception cref="InvalidDataException">The OS's or the BASIC's chip is the wrong size.</exception>
    /// <exception cref="ArgumentException">The 810's firmware is not 2 KB.</exception>
    public static AtariRoms LoadXlFromDirectory(string directory, string? diskDriveDirectory = null)
    {
        ArgumentNullException.ThrowIfNull(directory);
        byte[] image = First(XlSize, "co62024.rom", "co61598b.rom", "c300717.rom")
            ??
            [
                .. First(XlSize / 2, "co60616b.rom") ?? throw Missing(),
                .. First(XlSize / 2, "co60617b.rom") ?? throw Missing()
            ];

        string beside = Path.Join(Path.GetDirectoryName(Path.TrimEndingDirectorySeparator(Path.GetFullPath(directory))), "atari810");
        byte[]? drive = Atari810Firmware.LoadFromDirectory(diskDriveDirectory ?? beside)
            ?? Atari810Firmware.LoadFromDirectory(directory);

        return new(image, drive, First(BasicSize, "co60302a.rom", "co24947a.rom"));

        FileNotFoundException Missing() => new($"{directory} holds no XL or XE OS.");

        byte[]? First(int size, params ReadOnlySpan<string> names)
        {
            foreach (string name in names)
            {
                string path = Path.Join(directory, name);
                if (!File.Exists(path)) { continue; }
                byte[] chip = File.ReadAllBytes(path);
                return chip.Length == size
                    ? chip
                    : throw new InvalidDataException($"{name} is {chip.Length} bytes, not {size}.");
            }

            return null;
        }
    }
}
