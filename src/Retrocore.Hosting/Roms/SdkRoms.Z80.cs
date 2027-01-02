// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Machines.Coleco;
using Retrocore.Machines.Cpc;

namespace Retrocore.Hosting.Roms;

internal static partial class SdkRoms
{
    private static readonly (string Name, CpcModel Model)[] s_cpcs =
        [("464", CpcModel.Cpc464), ("664", CpcModel.Cpc664), ("6128", CpcModel.Cpc6128)];

    private static IEnumerable<KeyValuePair<string, SdkPiece[]>> Amstrad()
    {
        // The firmware and BASIC are the halves of one chip.
        foreach ((string name, CpcModel model) in s_cpcs)
        {
            yield return new(
                $"cpc/{name}",
                [
                    new(Image(CpcSdkModules.FirmwarePath, path => CpcSdkModules.AssembleFirmware(path, model))),
                    new(Image(CpcSdkModules.BasicPath, path => CpcSdkModules.AssembleBasic(path, model))),
                ]);
        }

        yield return Whole("cpc/amsdos", CpcSdkModules.AmsdosPath, CpcSdkModules.AssembleAmsdos);
    }

    private static IEnumerable<KeyValuePair<string, SdkPiece[]>> Coleco()
    {
        const int Chip = 0x2000;
        SdkImage smartWriter = From(ColecoSdkModules.SmartWriterSource, ColecoSdkModules.AssembleSmartWriter);
        SdkImage eos = From(ColecoSdkModules.EosSource, ColecoSdkModules.AssembleEos);
        yield return new("coleco/os7", [new(From(ColecoSdkModules.Os7Source, path => ColecoSdkModules.AssembleOs7(path)))]);
        yield return new("coleco/os7-pal", [new(From(ColecoSdkModules.Os7Source, path => ColecoSdkModules.AssembleOs7(path, pal: true)))]);
        yield return new("adam/smartwriter-1", [new(smartWriter, 0, Chip)]);
        yield return new("adam/smartwriter-2", [new(smartWriter, Chip, Chip)]);
        yield return new("adam/smartwriter-3", [new(smartWriter, 2 * Chip, Chip)]);

        // SmartWriter's end is in EOS's chip.
        yield return new("adam/eos", [new(eos), new(smartWriter, AdamRoms.SmartWriterSize)]);
        yield return new("adam/master", [new(From(ColecoSdkModules.MasterSource, ColecoSdkModules.AssembleMaster))]);
        yield return new("adam/keyboard", [new(From(ColecoSdkModules.KeyboardSource, ColecoSdkModules.AssembleKeyboard))]);
        yield return new("adam/printer", [new(From(ColecoSdkModules.PrinterSource, ColecoSdkModules.AssemblePrinter))]);
        yield return new("adam/data-pack", [new(From(ColecoSdkModules.DataPackSource, ColecoSdkModules.AssembleDataPack))]);
        yield return new("adam/disk", [new(From(ColecoSdkModules.DiskSource, ColecoSdkModules.AssembleDisk))]);

        static SdkImage From(string source, Func<string, AssemblyResult> assemble) =>
            Image(directory => Path.Join(ColecoSdkModules.SourceDirectory(directory), source), assemble);
    }
}
