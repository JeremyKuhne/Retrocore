// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Coleco;

/// <summary>
///  The Coleco Adam's ROMs: OS7, SmartWriter, EOS, the ADAMnet master's, keyboard's, printer's and Digital Data Pack
///  controller's 6801 mask ROMs and the disk drives' firmware.
/// </summary>
public sealed class AdamRoms
{
    /// <summary>
    ///  The size of SmartWriter: three 8K ROMs (U8, U20 and U21).
    /// </summary>
    public const int SmartWriterSize = 0x6000;

    /// <summary>
    ///  The size of the EOS ROM (U22), two 8K halves.
    /// </summary>
    public const int EosSize = 0x4000;

    /// <summary>
    ///  The size of a 6801's mask ROM.
    /// </summary>
    public const int MicrocontrollerSize = 0x800;

    /// <summary>
    ///  The disk drive's firmware's size.
    /// </summary>
    public const int DiskSize = AdamDiskBus.RomSize;

    /// <summary>
    ///  Creates the set.
    /// </summary>
    /// <param name="os7">OS7, the ColecoVision's 8K ROM (U2).</param>
    /// <param name="smartWriter">SmartWriter: the three 8K ROMs in order.</param>
    /// <param name="eos">The EOS ROM, 16K.</param>
    /// <param name="master">The ADAMnet master 6801's ROM (U6).</param>
    /// <param name="keyboard">The keyboard 6801's ROM (its U2).</param>
    /// <param name="dataPack">
    ///  The Digital Data Pack controller 6801's ROM (U24), or empty for an Adam without the drive.
    /// </param>
    /// <param name="disk">The disk drive's firmware (its U10), or empty for an Adam without disk drives.</param>
    /// <param name="printer">The printer 6801's ROM (its U2), or empty for an Adam without the printer.</param>
    /// <exception cref="ArgumentException">A ROM has the wrong size.</exception>
    public AdamRoms(
        ReadOnlySpan<byte> os7,
        ReadOnlySpan<byte> smartWriter,
        ReadOnlySpan<byte> eos,
        ReadOnlySpan<byte> master,
        ReadOnlySpan<byte> keyboard,
        ReadOnlySpan<byte> dataPack = default,
        ReadOnlySpan<byte> disk = default,
        ReadOnlySpan<byte> printer = default)
    {
        Check(os7, ColecoRoms.Os7Size, nameof(os7));
        Check(smartWriter, SmartWriterSize, nameof(smartWriter));
        Check(eos, EosSize, nameof(eos));
        Check(master, MicrocontrollerSize, nameof(master));
        Check(keyboard, MicrocontrollerSize, nameof(keyboard));
        if (!dataPack.IsEmpty) { Check(dataPack, MicrocontrollerSize, nameof(dataPack)); }
        if (!disk.IsEmpty) { Check(disk, DiskSize, nameof(disk)); }
        if (!printer.IsEmpty) { Check(printer, MicrocontrollerSize, nameof(printer)); }
        Os7 = os7.ToArray();
        SmartWriter = smartWriter.ToArray();
        Eos = eos.ToArray();
        Master = master.ToArray();
        Keyboard = keyboard.ToArray();
        DataPack = dataPack.ToArray();
        Disk = disk.ToArray();
        Printer = printer.ToArray();
    }

    /// <summary>
    ///  Gets OS7.
    /// </summary>
    public ReadOnlyMemory<byte> Os7 { get; }

    /// <summary>
    ///  Gets SmartWriter.
    /// </summary>
    public ReadOnlyMemory<byte> SmartWriter { get; }

    /// <summary>
    ///  Gets EOS.
    /// </summary>
    public ReadOnlyMemory<byte> Eos { get; }

    /// <summary>
    ///  Gets the ADAMnet master's ROM.
    /// </summary>
    public ReadOnlyMemory<byte> Master { get; }

    /// <summary>
    ///  Gets the keyboard's ROM.
    /// </summary>
    public ReadOnlyMemory<byte> Keyboard { get; }

    /// <summary>
    ///  Gets the Digital Data Pack controller 6801's ROM, empty without the drive.
    /// </summary>
    public ReadOnlyMemory<byte> DataPack { get; }

    /// <summary>
    ///  Gets the disk drive's firmware, empty without disk drives.
    /// </summary>
    public ReadOnlyMemory<byte> Disk { get; }

    /// <summary>
    ///  Gets the printer 6801's ROM, empty without the printer.
    /// </summary>
    public ReadOnlyMemory<byte> Printer { get; }

    /// <summary>
    ///  Gets the set with only the devices asked for, for an Adam with fewer devices on its network.
    /// </summary>
    /// <param name="dataPack">Whether to keep the Digital Data Pack controller's ROM.</param>
    /// <param name="disk">Whether to keep the disk drive's firmware.</param>
    /// <param name="printer">Whether to keep the printer's ROM.</param>
    /// <returns>The set.</returns>
    public AdamRoms Keeping(bool dataPack, bool disk, bool printer = false) =>
        new(
            Os7.Span,
            SmartWriter.Span,
            Eos.Span,
            Master.Span,
            Keyboard.Span,
            dataPack ? DataPack.Span : default,
            disk ? Disk.Span : default,
            printer ? Printer.Span : default);

    /// <summary>
    ///  Loads the ROMs by MAME's names from a folder of dumps: OS7 (<c>os7.u2</c>), SmartWriter revision 57
    ///  (<c>alf @1 rev 57 e3d5.u8</c>, <c>alf @2 rev 57 ae6a.u20</c>, <c>alf @3 rev 57 8534.u21</c>), EOS
    ///  (<c>eos 6 rev 57 08dd.u22</c>) and the master's ROM (<c>master rev a 174b.u6</c>), in the folder or its
    ///  <c>adam</c> folder, the keyboard's (<c>keyboard.u2</c>), in the folder or its <c>adam_kb</c> folder, and,
    ///  where it is there, the Digital Data Pack controller's (<c>tape rev a 8865.u24</c>), in the folder or its
    ///  <c>adam_ddp</c> folder, without which the Adam has no Data Pack drive, and the disk drives'
    ///  (<c>adam disk u10 ad 31 rev a 09-27-84.u10</c>), in the folder or its <c>adam_fdc</c> folder, without which it
    ///  has no disk drives, and the printer's (<c>printer.u2</c>), in the folder or its <c>adam_prn</c> folder, without
    ///  which it has no printer.
    /// </summary>
    /// <param name="directory">The folder.</param>
    /// <returns>The ROMs.</returns>
    /// <exception cref="FileNotFoundException">A dump is missing.</exception>
    /// <exception cref="ArgumentException">A dump has the wrong size.</exception>
    public static AdamRoms Load(string directory)
    {
        byte[]? Find(string set, string name)
        {
            foreach (string folder in (string[])["", set])
            {
                string path = Path.Join(directory, folder, name);
                if (File.Exists(path)) { return File.ReadAllBytes(path); }
            }

            return null;
        }

        byte[] Rom(string set, string name) =>
            Find(set, name) ?? throw new FileNotFoundException(
                $"There is no {name} in {directory} or its {set} folder.",
                Path.Join(directory, set, name));

        return new(
            Rom("adam", "os7.u2"),
            [
                .. Rom("adam", "alf @1 rev 57 e3d5.u8"),
                .. Rom("adam", "alf @2 rev 57 ae6a.u20"),
                .. Rom("adam", "alf @3 rev 57 8534.u21")
            ],
            Rom("adam", "eos 6 rev 57 08dd.u22"),
            Rom("adam", "master rev a 174b.u6"),
            Rom("adam_kb", "keyboard.u2"),
            Find("adam_ddp", "tape rev a 8865.u24"),
            Find("adam_fdc", "adam disk u10 ad 31 rev a 09-27-84.u10"),
            Find("adam_prn", "printer.u2"));
    }

    private static void Check(ReadOnlySpan<byte> rom, int size, string name)
    {
        if (rom.Length != size)
        {
            throw new ArgumentException($"The ROM is {size} bytes.", name);
        }
    }
}
