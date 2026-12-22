// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Alto;

/// <summary>
///  A model of Diablo drive the Alto's disk controller runs: its geometry, its timing and where a sector's records are.
/// </summary>
/// <remarks>
///  <para>
///   The geometry and the seek times are the <i>Alto Hardware Manual</i>'s (May 1979), figure 7. The bit clocks are the
///   disk control board's (drawing 216389H, "Data Handling" sheet 14), whose crystal "is disk dependent", 3,330 kHz for
///   the Model 31 and 5,000 kHz for the Model 44, halved for the bit clock. The addresses that a drive refuses are its
///   maintenance manual's: the <i>Series 30</i>'s (81503-03, July 1978), section 3, and the <i>Series 40</i>'s (81603,
///   April 1975), section 4.2.
///  </para>
///  <para>
///   The Model 44's sector is longer here than figure 7's. At 25 ms a turn, a sector is 5,208 of its bit cells, and the
///   standard microcode's write of one needs 5,151 after the 86 µs (215 cells) for which the board's one-shot ("Sector,
///   Error Wakeups", sheet 16) holds the word timing clear, so the data's last words would run past the next sector's
///   mark, where writing stops. The drawings and the board's parts list give that one-shot one value for both drives,
///   and it can't be much shorter, as the sector task needs up to about 70 µs. No document found says how the two fit,
///   so <see cref="SectorBits"/> is 5,500, 26.4 ms a turn: a write also counts five words after the data, and needs about
///   5,440 cells to end before the next mark. Everything else is as documented.
///  </para>
/// </remarks>
public sealed class DiabloModel
{
    private DiabloModel()
    {
    }

    /// <summary>
    ///  The Model 31: one removable pack of 203 cylinders. An Alto has one or two.
    /// </summary>
    public static DiabloModel Model31 { get; } = new()
    {
        Name = "Model 31",
        Cylinders = 203,
        LastCylinder = 202,
        CylinderMask = 0xFF,
        SeekMilliseconds = 15,
        SeekRootMilliseconds = 8.6,
        UnitsPerBit = 20_000,
        SectorBits = 5550,
        SectorLateBits = 144,
        HeaderSync = 670
    };

    /// <summary>
    ///  The Model 44: a removable and a fixed pack of 406 cylinders each, under one arm. An Alto has one.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The drive has cylinders 0-407, and the Alto uses 0-405 of them (section 6.0's disk address, 0-625B).
    ///  </para>
    /// </remarks>
    public static DiabloModel Model44 { get; } = new()
    {
        Name = "Model 44",
        Cylinders = 406,
        LastCylinder = 407,
        CylinderMask = 0x1FF,
        SeekMilliseconds = 8,
        SeekRootMilliseconds = 3,
        UnitsPerBit = 13_320,
        SectorBits = 5500,
        SectorLateBits = 215,
        HeaderSync = 741
    };

    /// <summary>
    ///  Gets the model's name, such as <c>Model 31</c>.
    /// </summary>
    public required string Name { get; init; }

    /// <summary>
    ///  Gets the cylinders the Alto uses.
    /// </summary>
    public required int Cylinders { get; init; }

    /// <summary>
    ///  Gets the highest cylinder a seek may name (Logical Address Interlock).
    /// </summary>
    public required int LastCylinder { get; init; }

    /// <summary>
    ///  Gets the track address lines the drive takes: 8 on the Model 31, 9 on the Model 44.
    /// </summary>
    public required int CylinderMask { get; init; }

    /// <summary>
    ///  Gets the milliseconds of every seek.
    /// </summary>
    public required double SeekMilliseconds { get; init; }

    /// <summary>
    ///  Gets the milliseconds that a seek takes for the square root of the cylinders it crosses.
    /// </summary>
    public required double SeekRootMilliseconds { get; init; }

    /// <summary>
    ///  Gets the length of a bit cell, in the controller's units of 1/33,300 µs.
    /// </summary>
    public required int UnitsPerBit { get; init; }

    /// <summary>
    ///  Gets the bit cells in a sector.
    /// </summary>
    public required int SectorBits { get; init; }

    /// <summary>
    ///  Gets the bit cells for which a sector's mark holds the word timing clear, about 86 µs, and by whose end the
    ///  sector task must have answered.
    /// </summary>
    public required int SectorLateBits { get; init; }

    /// <summary>
    ///  Gets the cell of the header's 1 bit, as a sector write leaves it.
    /// </summary>
    public required int HeaderSync { get; init; }

    /// <summary>
    ///  Gets the cell of the label's 1 bit, as a sector write leaves it.
    /// </summary>
    public int LabelSync => HeaderSync + 208;

    /// <summary>
    ///  Gets the cell of the data's 1 bit, as a sector write leaves it.
    /// </summary>
    public int DataSync => HeaderSync + 512;

    /// <summary>
    ///  Gets the sectors on a pack.
    /// </summary>
    public int SectorCount => Cylinders * DiabloPack.Heads * DiabloPack.Sectors;

    /// <summary>
    ///  Gets the bytes in a pack's image.
    /// </summary>
    public int ImageBytes => SectorCount * DiabloPack.ImageSectorWords * 2;

    /// <summary>
    ///  Finds the model whose pack's image is a number of bytes.
    /// </summary>
    /// <param name="bytes">The bytes.</param>
    /// <returns>The model, or <see langword="null"/> if neither's is.</returns>
    public static DiabloModel? ForImage(long bytes) =>
        bytes == Model31.ImageBytes ? Model31 : bytes == Model44.ImageBytes ? Model44 : null;
}
