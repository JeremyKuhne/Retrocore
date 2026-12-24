// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Macintosh;

/// <summary>
///  A Macintosh model: what differs between the machines with the classic logic board, and the Macintosh SE.
/// </summary>
/// <param name="Id">The machine's id.</param>
/// <param name="Name">Its name.</param>
/// <param name="RamSize">The size of its memory, in bytes.</param>
/// <param name="RomSize">The size of its ROM, in bytes.</param>
public sealed record MacModel(string Id, string Name, int RamSize, int RomSize)
{
    private const int Megabyte = 0x10_0000;

    /// <summary>
    ///  Gets the original Macintosh of 1984, which became the Macintosh 128K.
    /// </summary>
    public static MacModel Mac128K { get; } = new("mac128k", "Macintosh 128K", 0x2_0000, 0x1_0000);

    /// <summary>
    ///  Gets the Macintosh 512K, the same board with larger memory chips.
    /// </summary>
    public static MacModel Mac512K { get; } = new("mac512k", "Macintosh 512K", 0x8_0000, 0x1_0000);

    /// <summary>
    ///  Gets the Macintosh 512K enhanced of 1986: the 512K with the Plus's ROM, 800K drive and clock. It has the 512K's
    ///  id, as a model of it.
    /// </summary>
    public static MacModel Mac512KEnhanced { get; } = new("mac512k", "Macintosh 512K enhanced", 0x8_0000, 0x2_0000)
    {
        HasDoubleSidedDrives = true,
        HasExtendedClock = true
    };

    /// <summary>
    ///  Gets the Macintosh Plus of 1986: memory in sockets, a 128K ROM, a SCSI port, 800K drives, the clock with 256
    ///  bytes of memory, and a keyboard with the keypad built in.
    /// </summary>
    public static MacModel MacPlus { get; } = new("macplus", "Macintosh Plus", Megabyte, 0x2_0000)
    {
        RamSizes = [Megabyte, 2 * Megabyte, 5 * Megabyte / 2, 4 * Megabyte],
        HasScsi = true,
        HasDoubleSidedDrives = true,
        HasExtendedClock = true,
        HasBuiltInKeypad = true
    };

    /// <summary>
    ///  Gets the Macintosh SE of 1987: the Plus's parts on a board with a gate array in place of the PALs, the Apple
    ///  Desktop Bus, a 256K ROM and room for a second internal drive.
    /// </summary>
    public static MacModel MacSE { get; } = new("macse", "Macintosh SE", Megabyte, 0x4_0000)
    {
        RamSizes = MacPlus.RamSizes,
        HasScsi = true,
        HasDoubleSidedDrives = true,
        HasExtendedClock = true,
        HasBuiltInKeypad = true,
        IsSE = true
    };

    /// <summary>
    ///  Gets the Macintosh SE FDHD of 1989: the SE with a SWIM in the IWM's place, 1.4 MB drives and a ROM for them. It
    ///  has the SE's id, as a model of it.
    /// </summary>
    public static MacModel MacSEFdhd { get; } = MacSE with { Name = "Macintosh SE FDHD", HasSuperDrives = true };

    /// <summary>
    ///  Gets the Macintosh Classic of 1990: the SE FDHD's board made smaller, with no slot and no place for a second
    ///  internal drive, a screen whose brightness software sets, and a 512K ROM, the second half of which is a startup
    ///  disk. It has the SE's id, as a model of it.
    /// </summary>
    public static MacModel MacClassic { get; } = MacSEFdhd with
    {
        Name = "Macintosh Classic",
        RomSize = 0x8_0000,
        IsClassic = true
    };

    /// <summary>
    ///  Gets the sizes of memory it can have, in bytes.
    /// </summary>
    public IReadOnlyList<int> RamSizes { get; private init; } = [RamSize];

    /// <summary>
    ///  Gets whether it has a SCSI port.
    /// </summary>
    public bool HasScsi { get; private init; }

    /// <summary>
    ///  Gets whether its floppy drives are double-sided: the 800K ones, or the 1.4 MB ones
    ///  (<see cref="HasSuperDrives"/>).
    /// </summary>
    public bool HasDoubleSidedDrives { get; private init; }

    /// <summary>
    ///  Gets whether its floppy drives are the 1.4 MB ones, the FDHD or SuperDrive, on a SWIM.
    /// </summary>
    public bool HasSuperDrives { get; private init; }

    /// <summary>
    ///  Gets whether its clock has 256 bytes of parameter memory, and not 20.
    /// </summary>
    public bool HasExtendedClock { get; private init; }

    /// <summary>
    ///  Gets whether its keyboard has the numeric keypad and the arrow keys built in.
    /// </summary>
    public bool HasBuiltInKeypad { get; private init; }

    /// <summary>
    ///  Gets whether it has the Macintosh SE's board, with its gate array and the Apple Desktop Bus.
    /// </summary>
    public bool IsSE { get; private init; }

    /// <summary>
    ///  Gets whether it is the Macintosh Classic, whose board is otherwise the Macintosh SE's (<see cref="IsSE"/>).
    /// </summary>
    public bool IsClassic { get; private init; }
}
