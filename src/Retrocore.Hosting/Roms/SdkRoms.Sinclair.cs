// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Spectrum;

namespace Retrocore.Hosting.Roms;

internal static partial class SdkRoms
{
    private static IEnumerable<KeyValuePair<string, SdkPiece[]>> Sinclair()
    {
        for (int number = 1; number <= Zx81SdkModules.Versions; number++)
        {
            int version = number;
            yield return Whole(
                $"zx81/{version}",
                directory => Path.Join(Zx81SdkModules.SourceDirectory(directory), Zx81SdkModules.Source),
                path => Zx81SdkModules.Assemble(path, version));
        }

        yield return Whole(
            "zx80",
            directory => Path.Join(Zx81SdkModules.SourceDirectory(directory), Zx81SdkModules.Zx80Source),
            Zx81SdkModules.AssembleZx80);

        yield return new("spectrum/48", [Spectrum(SpectrumModel.Spectrum48K, 0)]);
        yield return new("spectrum/128-0", [Spectrum(SpectrumModel.Spectrum128, 0)]);
        yield return new("spectrum/128-1", [Spectrum(SpectrumModel.Spectrum128, 1)]);
        yield return new("spectrum/plus2-0", [Spectrum(SpectrumModel.Plus2, 0)]);
        yield return new("spectrum/plus2-1", [Spectrum(SpectrumModel.Plus2, 1)]);

        // Each of the +3's two chips has two ROMs.
        yield return new("spectrum/plus3-01", [Spectrum(SpectrumModel.Plus3, 0), Spectrum(SpectrumModel.Plus3, 1)]);
        yield return new("spectrum/plus3-23", [Spectrum(SpectrumModel.Plus3, 2), Spectrum(SpectrumModel.Plus3, 3)]);
        for (int number = 1; number <= SpectrumSdkModules.Interface1Versions; number++)
        {
            int version = number;
            yield return Whole(
                $"interface1/{version}",
                directory => Path.Join(SpectrumSdkModules.SourceDirectory(directory), SpectrumSdkModules.Interface1Source),
                path => SpectrumSdkModules.AssembleInterface1(path, version));
        }

        static SdkPiece Spectrum(SpectrumModel model, int number) => new(Image(
            directory => Path.Join(SpectrumSdkModules.SourceDirectory(directory), SpectrumSdkModules.Sources(model)[number]),
            path => SpectrumSdkModules.Assemble(path, model)));
    }

    private static IEnumerable<KeyValuePair<string, SdkPiece[]>> JupiterAce()
    {
        // The Ace's ROM is in two chips.
        SdkImage forth = Image(
            directory => Path.Join(JupiterAceSdkModules.SourceDirectory(directory), JupiterAceSdkModules.Source),
            JupiterAceSdkModules.Assemble);

        yield return new("jupiter-ace/low", [new(forth, 0, Machines.JupiterAce.JupiterAceRoms.ChipSize)]);
        yield return new("jupiter-ace/high", [new(forth, Machines.JupiterAce.JupiterAceRoms.ChipSize)]);
    }
}
