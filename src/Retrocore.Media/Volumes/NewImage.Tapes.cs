// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Acorn;
using Retrocore.Media.Atari;
using Retrocore.Media.Commodore;

namespace Retrocore.Media.Volumes;

public static partial class NewImage
{
    /// <summary>
    ///  Gets the kinds of tape that it makes, with no files on them.
    /// </summary>
    public static IReadOnlyList<NewImageKind> Tapes { get; } =
    [
        new("tape-c64", "Commodore 64 tape", [".tap", ".t64"], Boots: false) { IsTape = true },
        new("tape-vic20", "Commodore VIC-20 tape", [".tap"], Boots: false) { IsTape = true },
        new("tape-pet", "Commodore PET tape", [".tap"], Boots: false) { IsTape = true },
        new("tape-bbc", "BBC Micro and Electron tape", [".uef"], Boots: false) { IsTape = true },
        new("tape-atari", "Atari 8-bit tape", [".cas"], Boots: false) { IsTape = true },
        new("tape-ti99", Ti99TapeFiles.Tape, [".wav"], Boots: false) { IsTape = true },
        new("tape-altair", AltairTapeFiles.Tape, [".tap"], Boots: false) { IsTape = true },
        new("tape-apple1", Apple1TapeFiles.Tape, [".wav"], Boots: false) { IsTape = true },
        new("tape-trs80", "TRS-80 tape", [".cas"], Boots: false) { IsTape = true },
        new("tape-coco", CocoTapeFiles.Tape, [".cas", ".wav"], Boots: false) { IsTape = true },
        new("tape-model100", Model100TapeFiles.Tape, [".wav"], Boots: false) { IsTape = true }
    ];

    /// <summary>
    ///  Gets every kind of disk and tape that it makes.
    /// </summary>
    public static IReadOnlyList<NewImageKind> All => [.. Kinds, .. Tapes, .. Unformatted];

    private static byte[] Tape(NewImageKind kind, string extension) => (kind.Id, extension) switch
    {
        ("tape-c64", ".t64") => T64Format.Write([], []),
        ("tape-c64", _) => TapFormat.Write([], TapFormat.C64Machine),
        ("tape-vic20", _) => TapFormat.Write([], TapFormat.Vic20Machine),
        ("tape-pet", _) => TapFormat.Write([], TapFormat.PetMachine),
        ("tape-bbc", _) => UefFormat.Write([]),
        ("tape-atari", _) => new AtariTape().ToCas(),
        ("tape-altair", _) => [],
        ("tape-trs80", _) => Trs80TapeFiles.Blank(),
        ("tape-coco", ".cas") => CocoTapeFiles.Blank(),
        (_, ".wav") => TapeMark.Blank(kind.System),
        _ => throw new ArgumentException($"'{kind.Id}' is not a kind of tape it makes.", nameof(kind))
    };
}
