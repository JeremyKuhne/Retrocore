// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6809;

namespace Retrocore.Machines.Coco;

/// <summary>
///  How a Color Computer or a compatible is built: its model, RAM, CPU and video chip.
/// </summary>
public sealed record CocoConfiguration
{
    /// <summary>
    ///  Gets the model.
    /// </summary>
    public CocoModel Model { get; init; } = CocoModel.Coco2;

    /// <summary>
    ///  Gets the model's board.
    /// </summary>
    public CocoBoard Board => Model switch
    {
        CocoModel.Dragon32 => CocoBoard.Dragon32,
        CocoModel.Dragon64 => CocoBoard.Dragon64,
        CocoModel.Tano64 => CocoBoard.Tano64,
        CocoModel.Dragon200 => CocoBoard.Dragon200,
        _ => CocoBoard.Coco
    };

    /// <summary>
    ///  Gets the RAM in kilobytes: 4, 16, 32 or 64 on a CoCo 1, 16 or 64 on a CoCo 2, 128 or 512 on a CoCo 3, 32 or
    ///  64 on a Dragon 32, and 64 on the other Dragons; null picks the model's default (16, 64, 128, 32 and 64).
    /// </summary>
    public int? RamKilobytes { get; init; }

    /// <summary>
    ///  Gets whether a CoCo 1 or 2 has the MC6847T1, with true lowercase, as the CoCo 2B has.
    /// </summary>
    public bool LowercaseVdg { get; init; }

    /// <summary>
    ///  Gets the artifact colors a composite monitor shows in 256-dot two-color graphics; on a CoCo 3, also in the
    ///  GIME's 256 and 320-dot two-color and 512 and 640-dot two and four-color graphics, in the order
    ///  <c>$FF98</c>'s burst phase bit leaves. A PAL machine, as the Dragons but the Tano are, shows none.
    /// </summary>
    public CocoArtifactColors ArtifactColors { get; init; }

    /// <summary>
    ///  Gets whether a CoCo 3 shows its colors on the RGB monitor (the CM-8) rather than a composite one.
    /// </summary>
    public bool RgbMonitor { get; init; }

    /// <summary>
    ///  Gets which GIME a CoCo 3 has: the 1986 one, the default, or the 1987 one, whose timer counts one less.
    /// </summary>
    public CocoGimeRevision GimeRevision { get; init; }

    /// <summary>
    ///  Gets which CPU is in the socket: the MC6809E, the default, or the HD6309E that many owners put in its place.
    /// </summary>
    public M6809Variant Cpu { get; init; }

    /// <summary>
    ///  Gets the RAM in bytes, the default applied.
    /// </summary>
    public int RamBytes => (RamKilobytes ?? DefaultRamKilobytes(Model)) * 1024;

    /// <summary>
    ///  Gets a model's default RAM in kilobytes.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <returns>16 for a CoCo 1, 64 for a CoCo 2, 128 for a CoCo 3, 32 for a Dragon 32 and 64 for the others.</returns>
    public static int DefaultRamKilobytes(CocoModel model) => model switch
    {
        CocoModel.Coco1 => 16,
        CocoModel.Dragon32 => 32,
        CocoModel.Coco3 => 128,
        _ => 64
    };

    /// <summary>
    ///  Checks that the parts fit the model.
    /// </summary>
    /// <exception cref="ArgumentException">A setting does not fit the model.</exception>
    internal void Validate()
    {
        int kilobytes = RamKilobytes ?? DefaultRamKilobytes(Model);
        bool valid = Model switch
        {
            CocoModel.Coco1 => kilobytes is 4 or 16 or 32 or 64,
            CocoModel.Coco2 => kilobytes is 16 or 64,
            CocoModel.Dragon32 => kilobytes is 32 or 64,
            CocoModel.Coco3 => kilobytes is 128 or 512,
            _ => kilobytes == 64
        };

        if (!valid)
        {
            throw new ArgumentException(Model switch
            {
                CocoModel.Coco1 => "A CoCo 1 has 4, 16, 32 or 64 KB of RAM.",
                CocoModel.Coco2 => "A CoCo 2 has 16 or 64 KB of RAM.",
                CocoModel.Dragon32 => "A Dragon 32 has 32 or 64 KB of RAM.",
                CocoModel.Coco3 => "A CoCo 3 has 128 or 512 KB of RAM.",
                _ => $"A {Board.Name} has 64 KB of RAM."
            });
        }

        if (LowercaseVdg && Board.IsDragon)
        {
            throw new ArgumentException("A Dragon has the MC6847, without lowercase.");
        }

        if (LowercaseVdg && Model == CocoModel.Coco3)
        {
            throw new ArgumentException("The CoCo 3's GIME has its own character set; the MC6847T1 is a CoCo 1 or 2 option.");
        }

        if (GimeRevision != CocoGimeRevision.Gime1986 && Model != CocoModel.Coco3)
        {
            throw new ArgumentException("Only the CoCo 3 has a GIME.");
        }
    }
}
