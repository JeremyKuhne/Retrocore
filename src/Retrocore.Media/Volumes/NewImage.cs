// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Media.Acorn;
using Retrocore.Media.Altair;
using Retrocore.Media.Alto;
using Retrocore.Media.Atari;
using Retrocore.Media.Commodore;
using Retrocore.Media.Fat;
using Retrocore.Media.Floppy;
using Retrocore.Media.Lisa;
using Retrocore.Media.Macintosh;
using Retrocore.Media.Partitions;
using Retrocore.Media.Ti99;
using Retrocore.Media.Tpdd;
using Retrocore.Media.Trs80;

namespace Retrocore.Media.Volumes;

/// <summary>
///  Makes images of formatted disks: empty, or with the system of another disk, so that they start their machine; and of
///  disks for a machine to format; and of blank tapes.
/// </summary>
/// <remarks>
///  <para>
///   No system's own code is in Retrocore, so a disk that starts its machine takes it from one that does: its boot
///   sectors or tracks, and on ProDOS, SOS and Apple Pascal the files that they start.
///  </para>
/// </remarks>
public static partial class NewImage
{
    /// <summary>
    ///  The name of a new volume that is given none.
    /// </summary>
    public const string UsualName = "BLANK";

    private const int FloppyKilobytes = DiskBlocks.DiskSize / 1024;
    private const byte CpmBlank = 0xE5;

    // The size of Atari's first hard disk, the SH204.
    private const int HardDiskKilobytes = 20 * 1024;

    // The PC AT BIOS's drives of types 2 (615 cylinders of 4 heads), 1 (306 of 4), the smallest, and 9 (900 of 15), the
    // largest, each with 17 sectors a track, and what the 286 clone's BIOS reaches with 1,024 cylinders of 16 heads and 63
    // sectors.
    private const int PcHardKilobytes = 615 * 4 * 17 / 2;
    private const int PcHardLeastKilobytes = 306 * 4 * 17 / 2;
    private const int PcAtMostKilobytes = 900 * 15 * 17 / 2;
    private const int PcHardMostKilobytes = 1024 * 16 * 63 / 2;

    // What a cylinder of a TI-99/4A's hard disk holds, and a drive of 20 MB with 615 of them, as Myarc's manual lists it.
    private const int Ti99CylinderKilobytes = Ti99HardDisk.Heads * Ti99HardDisk.SectorsPerTrack * Ti99HardDisk.SectorSize / 1024;
    private const int Ti99HardKilobytes = Ti99CylinderKilobytes * 615;

    // Apple's 5 MB drive for the Lisa and Apple III.
    private const int ProFileKilobytes = ProFileImage.FiveMegabyteBlocks / 2;

    private static readonly string[] s_apple = [".woz", ".dsk", ".po", ".do", ".2mg"];
    private static readonly string[] s_adfs = [".adf", ".dmk", ".imd", ".hfe"];
    private static readonly string[] s_trs80 = [".dmk", ".jv3", ".imd", ".hfe"];
    private static readonly string[] s_lisa = [".dc42", ".image"];
    private static readonly string[] s_profile = [".image", ".dc42"];
    private static readonly string[] s_model2 = [".imd", ".dmk", ".hfe"];
    private static readonly string[] s_dragon = [".vdk", ".dsk", ".dmk", ".hfe"];
    private static readonly string[] s_os9 = [".dsk", ".vdk", ".dmk", ".hfe"];
    private static readonly string[] s_macintosh = [".img", ".dsk", ".dc42", ".moof"];
    private static readonly string[] s_pc = [".img", ".ima", ".dmk", ".imd", ".hfe"];
    private static readonly string[] s_msx = [".dsk", ".dmk", ".imd", ".hfe"];
    private static readonly string[] s_atariSt = [".st", ".msa", ".dmk", ".imd", ".hfe"];

    /// <summary>
    ///  Gets the kinds of formatted disk that it makes.
    /// </summary>
    public static IReadOnlyList<NewImageKind> Kinds { get; } =
    [
        new("dos33", "DOS 3.3", s_apple),
        new("dos32", "DOS 3.2", [".woz", ".d13"]),
        new("prodos", "ProDOS or SOS", [".woz", ".po", ".dsk", ".do", ".2mg", ".hdv"], LongestName: 15, Kilobytes: (FloppyKilobytes, 32767, FloppyKilobytes)),
        new("pascal", "Apple Pascal", s_apple, LongestName: 7),
        new("pascal-35", "Apple Pascal (3.5-inch)", [".po", ".2mg", ".woz"], LongestName: 7),
        new("cpm-softcard", "CP/M (SoftCard)", s_apple),
        new("cpm-altair", "CP/M (Altair 8-inch)", [".dsk"]),
        new("cpm-altair-minidisk", "CP/M (Altair Minidisk)", [".dsk"]),
        new("cpm-8inch", "CP/M (8-inch, IBM 3740)", [".dsk", ".dmk", ".imd", ".hfe"]),
        new("cpm-kaypro2", "CP/M (Kaypro II)", [".img", ".dmk", ".imd", ".hfe"]),
        new("cpm-kaypro4", "CP/M (Kaypro 4)", [".img", ".dmk", ".imd", ".hfe"]),
        new("cpm-model4", "CP/M (TRS-80 Model 4)", s_trs80),
        new("cpm-adam", "CP/M (Adam)", [".dsk", ".ddp"]),
        new("ldos", "LDOS 5.1", s_trs80, LongestName: 8, Boots: false),
        new("trsdos6", "TRSDOS 6.2", s_trs80, LongestName: 8, Boots: false),
        new("lsdos", "LS-DOS 6.3", s_trs80, LongestName: 8, Boots: false),
        new("ldos-360", "LDOS 5.1, two sides", s_trs80, LongestName: 8, Boots: false),
        new("ldos-720", "LDOS 5.1, two sides of 80 tracks", s_trs80, LongestName: 8, Boots: false),
        new("trsdos6-360", "TRSDOS 6.2, two sides", s_trs80, LongestName: 8, Boots: false),
        new("trsdos6-720", "TRSDOS 6.2, two sides of 80 tracks", s_trs80, LongestName: 8, Boots: false),
        new("lsdos-360", "LS-DOS 6.3, two sides", s_trs80, LongestName: 8, Boots: false),
        new("lsdos-720", "LS-DOS 6.3, two sides of 80 tracks", s_trs80, LongestName: 8, Boots: false),
        new("trsdos-model2-12", "TRSDOS 1.2 (Model II)", s_model2, LongestName: 8, Boots: false),
        new("trsdos-model2", "TRSDOS 2.0 (Model II)", s_model2, LongestName: 8, Boots: false),
        new("rsdos", "Color Computer Disk BASIC", [".dsk", ".dmk", ".imd", ".hfe"], Boots: false),
        new("dragondos", "DragonDOS (180K)", s_dragon, Boots: false),
        new("dragondos-360", "DragonDOS (360K)", s_dragon, Boots: false),
        new("dragondos-720", "DragonDOS (720K)", s_dragon, Boots: false),
        new("os9", "OS-9 (35 tracks)", s_os9, LongestName: Os9Disk.LongestDiskName, Boots: false),
        new("os9-180", "OS-9 (180K)", s_os9, LongestName: Os9Disk.LongestDiskName, Boots: false),
        new("os9-360", "OS-9 (360K)", s_os9, LongestName: Os9Disk.LongestDiskName, Boots: false),
        new("os9-720", "OS-9 (720K)", s_os9, LongestName: Os9Disk.LongestDiskName, Boots: false),
        new("commodore", "Commodore 1541 or 4040", [".d64", ".g64"], LongestName: CbmDosDisk.MaximumNameLength, Boots: false),
        new("commodore-1571", "Commodore 1571 (two sides)", [".d71", ".g71"], LongestName: CbmDosDisk.MaximumNameLength, Boots: false),
        new("commodore-2040", "Commodore 2040 (DOS 1)", [".d67", ".g64"], LongestName: CbmDosDisk.MaximumNameLength, Boots: false),
        new("commodore-1581", "Commodore 1581 (3.5-inch)", [".d81", ".dmk", ".imd", ".hfe"], LongestName: CbmDosDisk.MaximumNameLength, Boots: false),
        new("commodore-8050", "Commodore 8050", [".d80"], LongestName: CbmDosDisk.MaximumNameLength, Boots: false),
        new("commodore-8250", "Commodore 8250 or SFD-1001", [".d82"], LongestName: CbmDosDisk.MaximumNameLength, Boots: false),
        new("cpm-c64", "CP/M (Commodore 64)", [".d64", ".g64"]),
        new("cpm-c128", "CP/M Plus (C128, one side)", [".d64", ".g64"]),
        new("cpm-c128-ds", "CP/M Plus (C128, two sides)", [".d71", ".g71"]),
        new("cpm-c128-1581", "CP/M Plus (C128, 3.5-inch)", [".d81", ".dmk", ".imd", ".hfe"]),
        new("atari", "Atari DOS 2.0", [".atr", ".xfd"]),
        new("atari-enhanced", "Atari DOS 2.5 (1050)", [".atr", ".xfd"]),
        new("atari-double", "Atari DOS 2.0 (double density)", [".atr"]),
        new("mydos", "MyDOS (90K)", [".atr", ".xfd"]),
        new("mydos-enhanced", "MyDOS (130K)", [".atr", ".xfd"]),
        new("mydos-double", "MyDOS (180K)", [".atr"]),
        new("mydos-360", "MyDOS (360K)", [".atr"]),
        new("mydos-720", "MyDOS (720K)", [".atr"]),
        new("mydos-hd", "MyDOS (hard)", [".atr"], Kilobytes: (128, AtariDosDisk.MaximumSectors / 4, AtariDosDisk.MaximumSectors / 4)),
        new("acorn", "Acorn DFS", [".ssd", ".dsd", ".hfe"], LongestName: AcornDfsDisk.MaximumTitleLength, Boots: false),
        new("adfs", "Acorn ADFS (640K)", [".adl", ".dmk", ".imd", ".hfe"], LongestName: AdfsVolume.TitleLength, Boots: false),
        new("adfs-320", "Acorn ADFS (320K)", s_adfs, LongestName: AdfsVolume.TitleLength, Boots: false),
        new("adfs-160", "Acorn ADFS (160K)", s_adfs, LongestName: AdfsVolume.TitleLength, Boots: false),
        new("adam", "Adam EOS", [".dsk", ".ddp"], LongestName: 11, Boots: false),
        new("adam-320", "Adam EOS (two sides)", [".dsk"], LongestName: 11, Boots: false),
        new("ti99", "TI-99/4A", [".dsk", ".hfe"], LongestName: Ti99File.NameLength, Boots: false),
        new("ti99-double", "TI-99/4A (double-sided)", [".dsk", ".hfe"], LongestName: Ti99File.NameLength, Boots: false),
        new("ti99-pascal", "UCSD p-System (TI-99/4A)", [".dsk", ".hfe"], LongestName: 7, Boots: false),
        new("ti99-pascal-ds", "UCSD p-System (TI-99/4A, double-sided)", [".dsk", ".hfe"], LongestName: 7, Boots: false),
        new("ti99-hd", "TI-99/4A (hard)", [".img", ".hda"], LongestName: Ti99File.NameLength, Kilobytes: (Ti99CylinderKilobytes * 2, Ti99CylinderKilobytes * 1024, Ti99HardKilobytes), Boots: false),
        new("tpdd", "Portable Disk Drive", [".pdd1"], Boots: false),
        new("tpdd2", "Portable Disk Drive 2", [".pdd2"], Boots: false),
        new("alto", "Alto", [".dsk", ".dsk44"], Boots: false),
        new("alto-trident", "Alto (Trident)", [".dsk80", ".dsk300"], Boots: false),
        new("lisa", "Lisa (400K)", s_lisa, LongestName: LisaDisk.LongestName, Boots: false),
        new("lisa-hd", "Lisa ProFile", s_profile, LongestName: LisaDisk.LongestName, Kilobytes: (ProFileKilobytes, 64 * 1024, ProFileKilobytes), Boots: false),
        new("mac400", "Macintosh MFS (400K)", s_macintosh, LongestName: MacFormatter.LongestName, Boots: false),
        new("mac800", "Macintosh HFS (800K)", s_macintosh, LongestName: MacFormatter.LongestName, Boots: false),
        new("mac1440", "Macintosh HFS (1.4 MB)", s_macintosh, LongestName: MacFormatter.LongestName, Boots: false),
        new("mac-hd", "Macintosh HFS (hard)", [".hda", ".img"], LongestName: MacFormatter.LongestName, Kilobytes: (1024, 256 * 1024, HardDiskKilobytes), Boots: false),
        new("atarist", "Atari ST (720K)", s_atariSt, Boots: false),
        new("atarist-360", "Atari ST (360K)", s_atariSt, Boots: false),
        new("atarist-1440", "Atari Mega STE (1440K)", s_atariSt, Boots: false),
        new("atarist-hd", "Atari ST (hard)", [".img"], Kilobytes: (1024, 256 * 1024, HardDiskKilobytes), Boots: false),
        new("msx", "MSX (720K)", s_msx, Boots: false),
        new("msx-360", "MSX (360K)", s_msx, Boots: false),
        new("msdos", "MS-DOS (360K)", s_pc, Boots: false),
        new("msdos-160", "MS-DOS (160K)", s_pc, Boots: false),
        new("msdos-180", "MS-DOS (180K)", s_pc, Boots: false),
        new("msdos-320", "MS-DOS (320K)", s_pc, Boots: false),
        new("msdos-720", "MS-DOS (720K)", s_pc, Boots: false),
        new("msdos-1200", "MS-DOS (1.2 MB)", s_pc, Boots: false),
        new("msdos-1440", "MS-DOS (1.44 MB)", s_pc, Boots: false),
        new("msdos-hd", "MS-DOS (hard)", [".hda", ".img"], Kilobytes: (PcHardLeastKilobytes, PcHardMostKilobytes, PcHardKilobytes), Boots: false)
    ];

    /// <summary>
    ///  Gets the drives whose cylinders and heads a new IBM PC's fixed disk has: an AT's, or for one larger than all of
    ///  those its own, which the 286 clone with Retrocore's BIOS takes.
    /// </summary>
    /// <param name="kilobytes">What the disk holds, in K.</param>
    /// <returns>The drives.</returns>
    public static PcDriveTable PcDrivesFor(int kilobytes) =>
        kilobytes > PcAtMostKilobytes ? PcDriveTable.Any : PcDriveTable.At;

    /// <summary>
    ///  Gets the kinds of disk that it makes with nothing written on them, for their machines to format.
    /// </summary>
    public static IReadOnlyList<NewImageKind> Unformatted { get; } =
    [
        new("blank-apple2", "Unformatted 5.25-inch (Apple II)", [".woz"], Boots: false),
        new("blank-35", "Unformatted 3.5-inch (800K)", [".woz", ".moof"], Boots: false),
        new("blank-35-400", "Unformatted 3.5-inch (400K)", [".woz", ".moof"], Boots: false),
        new("blank-35-1440", "Unformatted 3.5-inch (1.4 MB)", [".moof"], Boots: false),
        new("blank-commodore", "Unformatted 5.25-inch (Commodore)", [".g64", ".g71"], Boots: false),
        new("blank-floppy", "Unformatted floppy (FM or MFM)", [".dmk", ".hfe"], Boots: false),
        new("blank-blocks", "Empty blocks (hard or 3.5-inch)", [".hda", ".hdv", ".img", ".po", ".2mg"], Kilobytes: (400, 256 * 1024, HardDiskKilobytes), Boots: false),
        new("blank-profile", "Empty ProFile (Lisa)", s_profile, Kilobytes: (ProFileKilobytes, 64 * 1024, ProFileKilobytes), Boots: false)
    ];

    /// <summary>
    ///  Makes an image.
    /// </summary>
    /// <param name="kind">The kind of disk.</param>
    /// <param name="extension">The image's extension, with its dot, which says its format.</param>
    /// <param name="name">The volume's name, or null for one that says nothing.</param>
    /// <param name="kilobytes">What it holds, in K, for a kind with a choice of sizes, or null for the usual.</param>
    /// <param name="system">A volume whose system it takes, to start its machine, or null for none.</param>
    /// <returns>The image's bytes.</returns>
    /// <exception cref="ArgumentException">
    ///  The kind has no such format, size or name, or does not take the system, or that volume has none to take.
    /// </exception>
    /// <exception cref="IOException">The system does not fit.</exception>
    /// <exception cref="InvalidDataException">The system's files are damaged.</exception>
    public static byte[] Create(NewImageKind kind, string extension, string? name = null, int? kilobytes = null, IMediaVolume? system = null)
    {
        ArgumentNullException.ThrowIfNull(kind);
        ArgumentNullException.ThrowIfNull(extension);
        extension = extension.ToLowerInvariant();
        if (!kind.Extensions.Contains(extension))
        {
            throw new ArgumentException($"A new {kind.Title} is {OneOf(kind.Extensions)}, not '{extension}'.", nameof(extension));
        }

        string label = Name(kind, name);
        if (kilobytes is { } size && (kind.Kilobytes is not { } sizes || size < sizes.Least || size > sizes.Most))
        {
            string holds = kind.Kilobytes is { } range ? $"holds {range.Least} to {range.Most}K" : "has one size";
            throw new ArgumentException($"A new {kind.Title} {holds}.", nameof(kilobytes));
        }

        if (system is not null && !kind.Boots)
        {
            throw new ArgumentException(
                kind.Id switch
                {
                    "rsdos" => "The Color Computer has Disk BASIC in ROM, so its disks need no system.",
                    "dragondos" or "dragondos-360" or "dragondos-720" => "DragonDOS is in the Dragon's controller's ROM, so its disks need no system.",
                    "os9" or "os9-180" or "os9-360" or "os9-720" => "A startable OS-9 disk is made with the system's own COBBLER or OS9GEN.",
                    _ when kind.Id.StartsWith("commodore", StringComparison.Ordinal) => "A Commodore drive has its DOS in ROM, so its disks need no system.",
                    "acorn" => "The BBC Micro has its DFS in ROM, so its disks need no system.",
                    "adfs" or "adfs-320" or "adfs-160" => "The ADFS is in ROM, so its disks need no system.",
                    "adam" or "adam-320" => "The Adam has EOS in ROM, so its disks and data packs need no system.",
                    "ti99" or "ti99-double" or "ti99-hd" => "The TI-99/4A has the disk's software in the controller card's ROM, so its disks need no system.",
                    "ti99-pascal" or "ti99-pascal-ds" => "The p-System is in the P-Code card's ROM, so its disks need no system.",
                    "tpdd" or "tpdd2" => "The Model 100 has its system in ROM, so its disks need none.",
                    "alto-trident" => "The Alto starts from a Diablo pack, not from a Trident one, so it needs no system.",
                    "alto" => "The Alto's system is installed for the pack it is on, so a startable pack is a copy of one, less its files.",
                    "lisa" => "A startable Lisa disk is made with the Workshop, which puts the system's own code on it.",
                    "lisa-hd" => "The Office System's and the Workshop's first disks make a ProFile anew as they put the system on it.",
                    "mac400" or "mac800" or "mac1440" or "mac-hd" => "A startable Macintosh disk is made with Apple's own Installer.",
                    "atarist-hd" => "A hard disk starts an Atari ST once Atari's HINSTALL.PRG has put its driver on it.",
                    _ when kind.Id.StartsWith("atarist", StringComparison.Ordinal) =>
                        "An Atari ST has TOS in ROM, so its disks need no system.",
                    _ when kind.Id.StartsWith("msdos", StringComparison.Ordinal) =>
                        "A startable MS-DOS disk is made with the system's own SYS or FORMAT /S.",
                    "msx" or "msx-360" =>
                        "A startable MSX-DOS disk is one that CALL FORMAT made on the MSX, with MSXDOS.SYS and COMMAND.COM copied to it.",
                    _ when kind.IsTape => "A tape has no system.",
                    _ when Unformatted.Contains(kind) => "An unformatted disk has no system.",
                    _ => $"A startable {kind.System} disk is made with the system's own BACKUP."
                },
                nameof(system));
        }

        byte[] image = kind.Id switch
        {
            "dos33" => Apple(DosDisk.Create(new byte[DosDisk.DosTrackCount * 16 * DosDisk.SectorSize], []), proDosOrder: false, extension),
            "dos32" => ThirteenSector(DosDisk.Create(new byte[DosDisk.DosTrackCount * 13 * DosDisk.SectorSize], [], 13), extension),
            "prodos" => ProDos(label, kilobytes ?? FloppyKilobytes, extension),
            "pascal" => Apple(PascalVolume.Format(label, proDosOrder: true), proDosOrder: true, extension),
            "pascal-35" => Pascal35(label, extension),
            "cpm-softcard" => Apple(Blank(CpmSectorOrder.SoftCardBytes), proDosOrder: false, extension),
            "cpm-altair" => Altair(AltairDiskLayout.EightInch),
            "cpm-altair-minidisk" => Altair(AltairDiskLayout.Minidisk),
            "cpm-8inch" => EightInch(extension),
            "cpm-kaypro2" => Kaypro(KayproFormat.SingleSidedLength, extension),
            "cpm-kaypro4" => Kaypro(KayproFormat.DoubleSidedLength, extension),
            "cpm-model4" => Trs80(Model4(), extension),
            "cpm-adam" => Blank(extension == ".ddp" ? EosVolumes.PackLength : AdamDiskFormat.SingleSidedLength),
            "cpm-c64" => CommodoreCpm(CommodoreCpmLayout.C64, extension),
            "cpm-c128" => CommodoreCpm(CommodoreCpmLayout.C128, extension),
            "cpm-c128-ds" => CommodoreCpm(CommodoreCpmLayout.C128DoubleSided, extension),
            "cpm-c128-1581" => CommodoreCpm(CommodoreCpmLayout.Drive1581, extension),
            "ldos" => Trs80(LdosFormatter.Format(0x51, label), extension),
            "trsdos6" => Trs80(LdosFormatter.Format(0x62, label), extension),
            "lsdos" => Trs80(LdosFormatter.Format(0x63, label), extension),
            "ldos-360" => Trs80(LdosFormatter.Format(0x51, label, cylinders: 40, sides: 2), extension),
            "ldos-720" => Trs80(LdosFormatter.Format(0x51, label, cylinders: 80, sides: 2), extension),
            "trsdos6-360" => Trs80(LdosFormatter.Format(0x62, label, cylinders: 40, sides: 2), extension),
            "trsdos6-720" => Trs80(LdosFormatter.Format(0x62, label, cylinders: 80, sides: 2), extension),
            "lsdos-360" => Trs80(LdosFormatter.Format(0x63, label, cylinders: 40, sides: 2), extension),
            "lsdos-720" => Trs80(LdosFormatter.Format(0x63, label, cylinders: 80, sides: 2), extension),
            "trsdos-model2-12" => Trs80(Model2Formatter.Format(isOlder: true, label), extension),
            "trsdos-model2" => Trs80(Model2Formatter.Format(isOlder: false, label), extension),
            "rsdos" => extension == ".dsk" ? RsDosDisk.Create([]) : Trs80(JvcFormat.Read(RsDosDisk.Create([])), extension),
            "dragondos" => Dragon(tracks: 40, sides: 1, extension),
            "dragondos-360" => Dragon(tracks: 40, sides: 2, extension),
            "dragondos-720" => Dragon(tracks: 80, sides: 2, extension),
            "os9" => Os9(label, tracks: 35, sides: 1, extension),
            "os9-180" => Os9(label, tracks: 40, sides: 1, extension),
            "os9-360" => Os9(label, tracks: 40, sides: 2, extension),
            "os9-720" => Os9(label, tracks: 80, sides: 2, extension),
            "commodore" => Commodore(label, extension, GcrDiskLayout.Dos2),
            "commodore-1571" => Commodore(label, extension, GcrDiskLayout.Drive1571),
            "commodore-2040" => Commodore(label, extension, GcrDiskLayout.Dos1),
            "commodore-1581" => Commodore(label, extension, Drive1581Layout.Disk),
            "commodore-8050" => Commodore(label, extension, Drive8050Layout.Drive8050),
            "commodore-8250" => Commodore(label, extension, Drive8050Layout.Drive8250),
            "atari" => Atari(720, 128, extension),
            "atari-enhanced" => Atari(1040, 128, extension),
            "atari-double" => Atari(720, 256, extension),
            "acorn" when extension == ".hfe" => Trs80(AcornDiskImage.Read(Acorn(label, ".ssd"), doubleSided: false), extension),
            "mydos" => Atari(720, 128, extension, myDos: true),
            "mydos-enhanced" => Atari(1040, 128, extension, myDos: true),
            "mydos-double" => Atari(720, 256, extension, myDos: true),
            "mydos-360" => Atari(1440, 256, extension, myDos: true),
            "mydos-720" => Atari(2880, 256, extension, myDos: true),
            "mydos-hd" => Atari((kilobytes ?? AtariDosDisk.MaximumSectors / 4) * 4, 256, extension, myDos: true),
            "acorn" => Acorn(label, extension),
            "adfs" => Adfs(label, AdfsDiskFormat.LargestSectors, extension),
            "adfs-320" => Adfs(label, 80 * AdfsDiskFormat.SectorsPerTrack, extension),
            "adfs-160" => Adfs(label, 40 * AdfsDiskFormat.SectorsPerTrack, extension),
            "adam" => EosVolumes.Create(label, extension == ".ddp" ? EosVolumes.PackLength : AdamDiskFormat.SingleSidedLength),
            "adam-320" => EosVolumes.Create(label, AdamDiskFormat.DoubleSidedLength),
            "ti99" => Ti99(Ti99Volumes.Create(label, sides: 1), extension),
            "ti99-double" => Ti99(Ti99Volumes.Create(label, sides: 2), extension),
            "ti99-pascal" => Ti99(Ti99Volumes.CreatePascal(label, sides: 1), extension),
            "ti99-pascal-ds" => Ti99(Ti99Volumes.CreatePascal(label, sides: 2), extension),
            "ti99-hd" => Ti99Hard(label, kilobytes ?? Ti99HardKilobytes),
            "tpdd" => TpddVolumes.Create(TpddModel.Tpdd1),
            "tpdd2" => TpddVolumes.Create(TpddModel.Tpdd2),
            "alto" => AltoFileSystem.Format(extension == ".dsk44" ? DiabloPages.Model44Cylinders : DiabloPages.Model31Cylinders),
            "alto-trident" => AltoFileSystem.FormatTrident(extension == ".dsk300" ? TridentPages.T300Heads : TridentPages.T80Heads),
            "lisa" => Lisa(label),
            "lisa-hd" => ProFile(label, kilobytes ?? ProFileKilobytes, extension),
            "mac400" => Macintosh(label, kilobytes: 400, extension),
            "mac800" => Macintosh(label, kilobytes: 800, extension),
            "mac1440" => Macintosh(label, kilobytes: 1440, extension),
            "mac-hd" => MacintoshHardDisk(label, kilobytes ?? HardDiskKilobytes),
            "atarist" => AtariSt(sides: 2, sectorsPerTrack: 9, extension),
            "atarist-360" => AtariSt(sides: 1, sectorsPerTrack: 9, extension),
            "atarist-1440" => AtariSt(sides: 2, sectorsPerTrack: 18, extension),
            "atarist-hd" => FatFormatter.HardDisk(kilobytes ?? HardDiskKilobytes),
            "msdos" => MsDos(kilobytes: 360, extension),
            "msdos-160" => MsDos(kilobytes: 160, extension),
            "msdos-180" => MsDos(kilobytes: 180, extension),
            "msdos-320" => MsDos(kilobytes: 320, extension),
            "msdos-720" => MsDos(kilobytes: 720, extension),
            "msdos-1200" => MsDos(kilobytes: 1200, extension),
            "msdos-1440" => MsDos(kilobytes: 1440, extension),
            "msdos-hd" => PcHardDisk(kilobytes ?? PcHardKilobytes),
            "msx" => Msx(sides: 2, extension),
            "msx-360" => Msx(sides: 1, extension),
            "blank-apple2" => WozDisk.CreateBlank().Export(),
            "blank-35" => RecordedDisk35.Blank(Disk35Format.Gcr800, isMoof: extension == ".moof").ToImage(),
            "blank-35-400" => RecordedDisk35.Blank(Disk35Format.Gcr400, isMoof: extension == ".moof").ToImage(),
            "blank-35-1440" => RecordedDisk35.Blank(Disk35Format.Mfm1440, isMoof: true).ToImage(),
            "blank-commodore" => G64Format.Write(CommodoreDisk.Blank(), both: extension == ".g71"),
            "blank-floppy" => extension == ".hfe" ? HfeFormat.CreateBlank(cylinders: 80, sides: 2) : UnformattedDmk(),
            "blank-blocks" => EmptyBlocks(kilobytes ?? HardDiskKilobytes, extension),
            "blank-profile" => ProFile(name: null, kilobytes ?? ProFileKilobytes, extension),
            _ when kind.IsTape => Tape(kind, extension),
            _ => throw new ArgumentException($"'{kind.Id}' is not a kind of disk it makes.", nameof(kind))
        };

        return system is null ? image : WithSystem(image, extension, system);
    }

    /// <summary>
    ///  Says why a volume of a kind of disk cannot have a name.
    /// </summary>
    /// <param name="kind">The kind of disk.</param>
    /// <param name="name">The name, in any case.</param>
    /// <returns>Why not, or null when it can.</returns>
    public static string? NameProblem(NewImageKind kind, string name)
    {
        ArgumentNullException.ThrowIfNull(kind);
        ArgumentNullException.ThrowIfNull(name);
        if (kind.LongestName == 0) { return $"A new {kind.Title} has no name."; }
        if (IsMacintosh(kind)) { return MacFormatter.NameProblem(name); }
        bool inner = kind.Id is "prodos" or "pascal" or "pascal-35";
        bool fits = name.Length != 0 && name.Length <= kind.LongestName && char.IsAsciiLetter(name[0]);
        return fits && name.All(character => char.IsAsciiLetterOrDigit(character) || (inner && character == '.'))
            ? null
            : $"'{name}' does not name a new {kind.Title}: its name is 1 to {kind.LongestName} letters{(inner ? ", digits and periods" : " and digits")}, a letter first.";
    }

    /// <summary>
    ///  Refuses a disk whose first sector, which starts its machine, has one byte throughout, as a data disk's does.
    /// </summary>
    /// <param name="system">The disk's volume.</param>
    /// <param name="boot">Its boot, or all of its system tracks.</param>
    /// <exception cref="ArgumentException">It has no system.</exception>
    internal static void CheckBoot(IMediaVolume system, ReadOnlySpan<byte> boot)
    {
        if (!boot[..DosDisk.SectorSize].ContainsAnyExcept(boot[0])) { throw NoSystem(system); }
    }

    /// <summary>
    ///  Makes the refusal of a disk that has no system.
    /// </summary>
    /// <param name="system">Its volume.</param>
    /// <returns>The exception.</returns>
    internal static ArgumentException NoSystem(IMediaVolume system) =>
        new($"The {system.FileSystem} disk has no system to copy.", nameof(system));

    /// <summary>
    ///  Makes the refusal of a disk of another system or size, or in a format that is only read.
    /// </summary>
    /// <param name="system">Its volume.</param>
    /// <param name="wanted">The system it should be of.</param>
    /// <returns>The exception.</returns>
    internal static ArgumentException OtherSystem(IMediaVolume system, string wanted) => new(
        system.FileSystem != wanted
            ? $"A new {wanted} disk does not take its system from a disk of {system.FileSystem}."
            : system is IEditableVolume
                ? $"The {wanted} disk is of another size, so its system does not fit."
                : $"The {wanted} disk is in a format that Retrocore only reads, so its system is not copied. Save it in another first.",
        nameof(system));

    // The volume's name as its system takes it, or a plain one.
    private static string Name(NewImageKind kind, string? name)
    {
        if (name is null) { return kind.LongestName == 0 ? "" : UsualName; }
        return NameProblem(kind, name) is { } problem ? throw new ArgumentException(problem, nameof(name)) : IsMacintosh(kind) || kind.Id is "lisa" or "lisa-hd" || kind.Id.StartsWith("adfs", StringComparison.Ordinal) ? name : name.ToUpperInvariant();
    }

    private static byte[] Lisa(string name)
    {
        TaggedBlockDevice device = new(DiskCopyImage.SectorsPerSide, DiskCopyImage.TagSize);
        LisaDisk.Create(device, name, DateTime.Now);
        return DiskCopyImage.Create(ImageConverter.NotMacintosh, device.Data, device.Tags, DiskCopyImage.MacintoshFormat(sides: 1)).ToImage();
    }

    private static bool IsMacintosh(NewImageKind kind) => kind.Id is "mac400" or "mac800" or "mac1440" or "mac-hd";

    // One volume on all of a SCSI disk, with room before it for the driver, which the SDK has the source of.
    private static byte[] MacintoshHardDisk(string? name, int kilobytes)
    {
        const int FirstVolume = 96;
        byte[] disk = PartitionedDisk.Create(new byte[kilobytes * 1024], PartitionScheme.Apple);
        return PartitionedDisk.ReadApple(disk, container: null)?.Add(length: null, "hfs", name, FirstVolume)
            ?? throw new InvalidOperationException("The new disk has no map.");
    }

    // An IBM PC AT's fixed disk as FDISK and FORMAT leave it: a primary DOS partition of up to 32 MB that the machine
    // starts from, and logical drives of up to 32 MB each in the extended partition for the rest. Its volumes have no
    // system until DOS's SYS puts one there. One larger than all of the AT's drives is for the 286 clone with Retrocore's
    // BIOS, which takes any size.
    private static byte[] PcHardDisk(int kilobytes)
    {
        byte[] disk = PartitionedDisk.Create(
            new byte[kilobytes * 1024],
            PartitionScheme.Pc,
            PcDrivesFor(kilobytes));

        while (PartitionedDisk.ReadPc(disk, container: null) is { Free: [_, ..] } partitioned)
        {
            try
            {
                disk = partitioned.Add(length: null);
            }
            catch (Exception exception) when (exception is IOException or ArgumentException)
            {
                // What is left is too small for a volume.
                break;
            }
        }

        PartitionedDisk made = PartitionedDisk.ReadPc(disk, container: null) ?? throw new InvalidOperationException("The new disk has no table.");
        return made.StartFrom(made.Partitions[0].Number);
    }

    private static byte[] Macintosh(string name, int kilobytes, string extension)
    {
        byte[] blocks = MacFormatter.Floppy(name, kilobytes);
        if (extension == ".moof") { return Recorded(blocks, isMoof: true); }
        if (extension != ".dc42") { return blocks; }
        return DiskCopyMfmImage.IsSize(blocks.Length)
            ? DiskCopyMfmImage.Write(blocks, name)
            : DiskCopyImage.Create(name, blocks, [], DiskCopyImage.MacintoshFormat(sides: kilobytes / 400)).ToImage();
    }

    // A 3.5-inch disk's blocks on tracks.
    private static byte[] Recorded(byte[] blocks, bool isMoof) => RecordedSectors35.Record(Disk35Disk.Load(blocks), isMoof).ToImage();

    private static byte[] WithSystem(byte[] image, string extension, IMediaVolume system)
    {
        // DOS's and CP/M's are on tracks that no file takes; the others' are files too.
        image = Open(image, extension).CopyBoot(system);
        foreach (string name in (system as ISystemVolume)?.SystemFiles ?? [])
        {
            // Another user of CP/M's can have a file of the name, which only the path tells apart.
            MediaFile file = system.List().First(file => (system is CpmFiles ? file.Path : file.Name) == name);
            string? type = system switch
            {
                ProDosVolume => $"${file.TypeCode:X2}",
                CpmFiles => null,
                _ => file.Type
            };

            image = Open(image, extension).Write(name, system.Read(file.Path), new(type, file.Address, Locked: file.Locked));
        }

        return image;
    }

    private static ISystemVolume Open(byte[] image, string extension) =>
        MediaRecognizer.Read(image, extension)[0].Volumes[0] as ISystemVolume
            ?? throw new InvalidOperationException("A new disk reads as another kind.");

    // A 140K disk's sectors in the order and the file that its extension says.
    private static byte[] Apple(byte[] sectors, bool proDosOrder, string extension)
    {
        bool blocks = extension is ".po" or ".2mg" or ".hdv";
        byte[] ordered = blocks == proDosOrder ? sectors : blocks ? DosDisk.ToProDosOrder(sectors) : DosDisk.FromProDosOrder(sectors);
        if (extension == ".2mg") { return TwoMg(ordered); }
        if (extension != ".woz") { return ordered; }
        return Writable(SectorDiskConverter.Convert(ordered, proDosOrder: false));
    }

    private static byte[] ThirteenSector(byte[] sectors, string extension) =>
        extension == ".woz" ? Writable(SectorDiskConverter.ConvertThirteenSector(sectors)) : sectors;

    private static byte[] Writable(WozDisk disk)
    {
        disk.IsWriteProtected = false;
        return disk.Export();
    }

    private static byte[] TwoMg(byte[] blocks) =>
        TwoImgContainer.Create((uint)(blocks.Length / DiskBlocks.BlockSize)).Wrap(blocks, locked: false);

    /// <summary>
    ///  Gets the formats that a kind of disk is made in when it holds some size.
    /// </summary>
    /// <param name="kind">The kind.</param>
    /// <param name="kilobytes">What it holds, in K, or null for the usual.</param>
    /// <returns>
    ///  Their extensions, the usual first. Only a 140K ProDOS disk has those of a 5.25-inch one, and one of another size is
    ///  a WOZ only when it is a 3.5-inch disk's, whose blocks are the usual.
    /// </returns>
    public static IReadOnlyList<string> ExtensionsOf(NewImageKind kind, int? kilobytes)
    {
        ArgumentNullException.ThrowIfNull(kind);
        return kind.Id == "prodos" && kilobytes is { } size && size != FloppyKilobytes
            ? [".po", ".2mg", .. IsWozSize(size) ? (string[])[".woz"] : [], ".hdv"]
            : kind.Extensions;
    }

    /// <summary>
    ///  Gets whether a WOZ image is of a disk of some size: a 5.25-inch one, or a 3.5-inch one of one or two sides.
    /// </summary>
    /// <param name="kilobytes">What the disk holds, in K.</param>
    /// <returns>Whether it is.</returns>
    public static bool IsWozSize(int kilobytes) => kilobytes is FloppyKilobytes or 400 or 800;

    private static byte[] ProDos(string name, int kilobytes, string extension)
    {
        byte[] blocks = new SosVolumeBuilder(name, kilobytes * 1024 / DiskBlocks.BlockSize).Build(proDosOrder: true);
        if (kilobytes == FloppyKilobytes) { return Apple(blocks, proDosOrder: true, extension); }
        return extension switch
        {
            ".2mg" => TwoMg(blocks),
            ".po" or ".hdv" => blocks,
            ".woz" when IsWozSize(kilobytes) => Recorded(blocks, isMoof: false),
            ".woz" => throw new ArgumentException($"A .woz disk is of {FloppyKilobytes}K, 400K or 800K, not {kilobytes}K.", nameof(extension)),
            _ => throw new ArgumentException($"A disk of {kilobytes}K is .po, .2mg or .hdv, or of 400K or 800K .woz; {extension} holds {FloppyKilobytes}K.", nameof(extension))
        };
    }

    private static byte[] Pascal35(string name, string extension)
    {
        byte[] blocks = new byte[MediaRecognizer.Pascal35Length];
        PascalVolume.Format(blocks, name, proDosOrder: true, mostFirst: false);
        return extension switch
        {
            ".2mg" => TwoMg(blocks),
            ".woz" => Recorded(blocks, isMoof: false),
            _ => blocks
        };
    }

    // CP/M's directory has no header: a formatted disk is one.
    private static byte[] Blank(int length)
    {
        byte[] blank = new byte[length];
        blank.AsSpan().Fill(CpmBlank);
        return blank;
    }

    private static byte[] Altair(AltairDiskLayout layout)
    {
        byte[] image = new byte[layout.ImageBytes];
        CpmSectorOrder.Altair(image, Blank(CpmSectorOrder.Altair(image).Length));
        return image;
    }

    private static byte[] EightInch(string extension)
    {
        byte[] sectors = Blank(Ibm3740Format.Length);
        return extension == ".dsk" ? sectors : Trs80(Ibm3740Format.Read(sectors), extension);
    }

    private static byte[] Kaypro(int length, string extension)
    {
        byte[] sectors = Blank(length);
        return extension == ".img" ? sectors : Trs80(KayproFormat.Read(sectors), extension);
    }

    // The DOS tells one disk from another by its ID alone, so each has one at random.
    private static byte[] Commodore(string name, string extension, CommodoreLayout layout)
    {
        const string Characters = "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789";
        CbmDosDisk disk = CbmDosDisk.Format(name, new(Random.Shared.GetItems<char>(Characters, 2)), layout);
        return extension switch
        {
            ".g64" or ".g71" => G64Format.Write(disk.ToDisk()),
            ".dmk" or ".imd" or ".hfe" => Trs80(D81Format.Read(disk.ToD64()), extension),
            _ => disk.ToD64()
        };
    }

    private static byte[] CommodoreCpm(CommodoreCpmLayout layout, string extension)
    {
        byte[] sectors = layout.Format();
        return extension switch
        {
            ".g64" => G64Format.Write(D64Format.Read(sectors)),
            ".g71" => G64Format.Write(D71Format.Read(sectors)),
            ".dmk" or ".imd" or ".hfe" => Trs80(D81Format.Read(sectors), extension),
            _ => sectors
        };
    }

    private static byte[] Atari(int sectors, int size, string extension, bool myDos = false)
    {
        AtariDisk disk = AtariDosDisk.Format(AtariDisk.Create(sectors, size), myDos).Disk;
        return extension == ".xfd" ? disk.ToXfd() : disk.ToAtr();
    }

    // 80 tracks, both sides of a two-sided disk with the title.
    private static byte[] Acorn(string title, string extension)
    {
        bool doubleSided = AcornDiskImage.IsDoubleSided(extension);
        AcornDfsDisk disk = AcornDfsDisk.Create();
        disk.Title = title;
        byte[] side = disk.ToImage();
        return doubleSided ? AcornVolumes.With(AcornVolumes.With([], doubleSided, 0, side, side.Length), doubleSided, 1, side, side.Length) : side;
    }

    private static byte[] Adfs(string title, int sectors, string extension)
    {
        byte[] disk = AdfsVolume.Format(title, sectors);
        return extension switch
        {
            ".adl" => AdfsDiskFormat.Reorder(disk, toImage: true),
            ".adf" => disk,
            _ => Trs80(AdfsDiskFormat.Read(disk, AdfsDiskFormat.Name), extension)
        };
    }

    private static FloppyDisk Model4()
    {
        const int Tracks = 40;
        const int Sectors = 18;
        FloppyDisk disk = new();
        for (int track = 0; track < Tracks; track++)
        {
            disk.Format(track, 0, [.. Enumerable.Range(1, Sectors).Select(sector => new FloppySector((byte)track, 0, (byte)sector, Blank(256), doubleDensity: true))]);
        }

        return disk;
    }

    private static byte[] AtariSt(int sides, int sectorsPerTrack, string extension)
    {
        byte[] sectors = FatFormatter.Floppy(sides, sectorsPerTrack);
        return extension switch
        {
            ".st" => sectors,
            ".msa" => MsaFormat.Encode(StDiskFormat.Read(sectors)).Bytes,
            _ => Trs80(StDiskFormat.Read(sectors), extension)
        };
    }

    private static byte[] MsDos(int kilobytes, string extension)
    {
        byte[] sectors = PcFormatter.Floppy(PcDiskShape.All.Single(shape => shape.Disk.Length == kilobytes * 1024));
        return extension is ".img" or ".ima" ? sectors : Trs80(PcDiskFormat.Read(sectors), extension);
    }

    private static byte[] Msx(int sides, string extension)
    {
        byte[] sectors = FatFormatter.MsxFloppy(sides);
        return extension == ".dsk" ? sectors : Trs80(StDiskFormat.Read(sectors), extension);
    }

    // Bare sectors of two sides have a header that says so.
    private static byte[] Dragon(int tracks, int sides, string extension)
    {
        byte[] header = sides == 1 ? [] : [JvcFormat.SectorsPerTrack, (byte)sides];
        return Coco([.. header, .. DragonDosDisk.Create(tracks, sides)], extension);
    }

    // OS-9's first sector says how many sides there are, so its image of bare sectors needs no header.
    private static byte[] Os9(string name, int tracks, int sides, string extension) =>
        Coco(Os9Disk.Create(tracks, sides, name, DateTime.Now, (ushort)Random.Shared.Next(ushort.MaxValue + 1)), extension);

    private static byte[] Coco(byte[] sectors, string extension) => extension switch
    {
        ".dsk" => sectors,
        ".vdk" => VdkFormat.Encode(JvcFormat.Read(sectors)).Bytes,
        _ => Trs80(JvcFormat.Read(sectors), extension)
    };

    private static byte[] Ti99(byte[] sectors, string extension) =>
        extension == ".dsk" ? sectors : Trs80(Ti99DiskFormat.Read(sectors), extension);

    private static byte[] Trs80(FloppyDisk disk, string extension) => extension switch
    {
        ".jv3" => Jv3Format.Write(disk),
        ".imd" => ImdFormat.Encode(disk).Bytes,
        ".hfe" => HfeFormat.Encode(disk).Bytes,
        _ => DmkFormat.Write(disk)
    };

    // Whole cylinders that hold as much.
    private static byte[] Ti99Hard(string name, int kilobytes)
    {
        int cylinders = (kilobytes + Ti99CylinderKilobytes - 1) / Ti99CylinderKilobytes;
        return Ti99HardDisk.CreateBlank(cylinders, name);
    }

    // Two sides of 80 tracks, each as long as a double-density one, with no sectors.
    private static byte[] UnformattedDmk()
    {
        const int Header = 16;
        const int Tracks = 80;
        const int TrackLength = 0x1900;
        byte[] image = new byte[Header + (Tracks * 2 * TrackLength)];
        image[1] = Tracks;
        BinaryPrimitives.WriteUInt16LittleEndian(image.AsSpan(2), TrackLength);
        return image;
    }

    private static byte[] EmptyBlocks(int kilobytes, string extension)
    {
        byte[] blocks = new byte[kilobytes * 1024];
        return extension == ".2mg" ? TwoMg(blocks) : blocks;
    }

    // A ProFile with the Lisa's file system, or without a name an empty one.
    private static byte[] ProFile(string? name, int kilobytes, string extension)
    {
        // DiskCopy images have whole groups of 16 blocks, as Apple's drives do.
        uint blocks = (uint)((kilobytes + 7) / 8 * 16);
        TaggedBlockDevice device = new(blocks, ProFileImage.TagSize);
        if (name is not null) { LisaDisk.Create(device, name, DateTime.Now); }
        return extension == ".dc42" ? ProFileImage.ToDiskCopyImage(device, ProFileImageCodec.DefaultName) : ProFileImage.ToRawImage(device);
    }

    private static string OneOf(IReadOnlyList<string> names) =>
        names.Count == 1 ? names[0] : $"{string.Join(", ", names.Take(names.Count - 1))} or {names[^1]}";
}
