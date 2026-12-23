// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Alto;

/// <summary>
///  A model of Century Data Trident drive the Alto's Trident controller runs, with the standard format of 9 sectors a
///  track.
/// </summary>
/// <remarks>
///  <para>
///   From R. D. Bates's <i>Trident disk for the Alto</i> (November 24, 1979): its figure 1 has the T-80's cylinders, heads
///   and turn, section 3 the standard format, and section 4 the usual seek times, 3 ms for a cylinder and 50 ms across
///   the pack, which a square root law goes through; a third of the pack, the usual measure of an average seek, then takes
///   29.4 ms, and figure 1 says 30. The Trident file system's memo in the same document has the T-300's 19 heads.
///  </para>
/// </remarks>
public sealed class TridentModel
{
    /// <summary>
    ///  The cylinders of either model.
    /// </summary>
    public const int Cylinders = 815;

    /// <summary>
    ///  The sectors on a track, as the drives' jumpers are set for the Alto.
    /// </summary>
    public const int Sectors = 9;

    private const double SeekMilliseconds = 1.293;
    private const double SeekRootMilliseconds = 1.707;

    private TridentModel()
    {
    }

    /// <summary>
    ///  The T-80: 5 heads, 80 megabytes.
    /// </summary>
    public static TridentModel T80 { get; } = new() { Name = "T-80", Format = "dsk80", Heads = 5 };

    /// <summary>
    ///  The T-300: 19 heads, 300 megabytes.
    /// </summary>
    public static TridentModel T300 { get; } = new() { Name = "T-300", Format = "dsk300", Heads = 19 };

    /// <summary>
    ///  Gets the model's name, such as <c>T-80</c>.
    /// </summary>
    public required string Name { get; init; }

    /// <summary>
    ///  Gets the extension of its packs' images, without the dot.
    /// </summary>
    public required string Format { get; init; }

    /// <summary>
    ///  Gets the heads, one for each surface that holds data.
    /// </summary>
    public required int Heads { get; init; }

    /// <summary>
    ///  Gets the sectors on a pack.
    /// </summary>
    public int SectorCount => Cylinders * Heads * Sectors;

    /// <summary>
    ///  Gets the bytes in a pack's image.
    /// </summary>
    public int ImageBytes => SectorCount * TridentPack.ImageSectorWords * 2;

    /// <summary>
    ///  Finds the model whose pack's image is a number of bytes.
    /// </summary>
    /// <param name="bytes">The bytes.</param>
    /// <returns>The model, or <see langword="null"/> if neither's is.</returns>
    public static TridentModel? ForImage(long bytes) =>
        bytes == T80.ImageBytes ? T80 : bytes == T300.ImageBytes ? T300 : null;

    /// <summary>
    ///  Gets how long a seek takes.
    /// </summary>
    /// <param name="cylinders">The cylinders it crosses.</param>
    /// <returns>The processor's cycles.</returns>
    internal static long SeekCycles(int cylinders)
    {
        double milliseconds = SeekMilliseconds + (SeekRootMilliseconds * Math.Sqrt(cylinders));
        return cylinders == 0 ? 0 : (long)(milliseconds * 1_000_000 / AltoDiskController.NanosecondsPerCycle);
    }
}
