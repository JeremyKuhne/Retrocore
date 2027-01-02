// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Machines.Msx;

namespace Retrocore.Hosting.Roms;

internal static partial class SdkRoms
{
    private static IEnumerable<KeyValuePair<string, SdkPiece[]>> Msx()
    {
        foreach ((string name, MsxModel model, bool pal) in
            ((string, MsxModel, bool)[])
            [
                ("svi728", MsxModel.Svi728, false),
                ("cx5mu", MsxModel.Cx5m, false),
                ("cx5m", MsxModel.Cx5m, true),
                ("nms8250", MsxModel.Nms8250, true),
                ("fsa1wx", MsxModel.FsA1wx, false)
            ])
        {
            yield return One($"msx/{name}-bios", MsxSdkModules.Source, path => MsxSdkModules.Assemble(path, model, pal));
            if (model is MsxModel.Svi728 or MsxModel.Cx5m) { continue; }
            yield return One($"msx/{name}-extension", MsxSdkModules.ExtensionSource, path => MsxSdkModules.AssembleExtensionRom(path, model));
            yield return One($"msx/{name}-disk", MsxSdkModules.DiskSource, path => MsxSdkModules.AssembleDiskRom(path, model));
        }

        yield return One(
            "msx/fsa1wx-kanji-driver",
            MsxSdkModules.KanjiDriverSource,
            static path => MsxSdkModules.AssembleKanjiDriver(path, MsxModel.FsA1wx));

        yield return One("msx/fsa1wx-music", MsxSdkModules.MusicSource, static path => MsxSdkModules.AssembleMusic(path, MsxModel.FsA1wx));
        yield return One("msx/kanji-characters", MsxSdkModules.KanjiCharactersSource, MsxSdkModules.AssembleKanjiCharacters);
        yield return One("msx/fscf351", MsxSdkModules.DiskSource, static path => MsxSdkModules.AssembleDiskRom(path, MsxModel.Svi728));
        yield return One("msx/sfg05", MsxSdkModules.FmUnitSource, MsxSdkModules.AssembleFmUnit);

        // The FS-A1ST's is one chip, here without Panasonic's programs, which have no source.
        yield return new(
            "msx/fsa1st-without-programs",
            [
                new(new(
                    static directory =>
                        from source in (string[])
                        [
                            MsxSdkModules.Source,
                            MsxSdkModules.ExtensionSource,
                            MsxSdkModules.KanjiDriverSource,
                            MsxSdkModules.MusicSource,
                            MsxSdkModules.DiskSource,
                            MsxSdkModules.Dos2Source
                        ]
                        select Path.Join(MsxSdkModules.SourceDirectory(directory), source),
                    MsxSdkModules.BuildStFirmware))
            ]);

        static KeyValuePair<string, SdkPiece[]> One(string name, string source, Func<string, AssemblyResult> assemble) =>
            Whole(name, directory => Path.Join(MsxSdkModules.SourceDirectory(directory), source), assemble);
    }
}
