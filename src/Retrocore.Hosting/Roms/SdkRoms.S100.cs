// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Machines.Osi;

namespace Retrocore.Hosting.Roms;

internal static partial class SdkRoms
{
    private static IEnumerable<KeyValuePair<string, SdkPiece[]>> S100()
    {
        foreach (AltairProm prom in AltairProm.All)
        {
            yield return Whole($"altair/{prom.Id}", prom.SourceIn, prom.Assemble);
        }

        yield return Card("north-star/mds-a", AltairSdkModules.NorthStarSource, AltairSdkModules.AssembleNorthStar);
        yield return Card(
            "north-star/mds-a-d",
            AltairSdkModules.NorthStarDoubleDensitySource,
            AltairSdkModules.AssembleNorthStarDoubleDensity);

        yield return new(
            "sol/solos",
            [
                new(new(
                    directory => [Path.Join(SolSdkModules.SourceDirectory(directory), SolSdkModules.SolosSource)],
                    directory => SolSdkModules.AssembleSolos(directory).Sections[0].Bytes.ToArray()))
            ]);

        static KeyValuePair<string, SdkPiece[]> Card(string name, string source, Func<string?, AssemblyResult> assemble) => new(
            name,
            [
                new(new(
                    directory => [AltairSdkModules.SourceIn(directory, source)],
                    directory => assemble(directory).Sections[0].Bytes.ToArray()))
            ]);
    }

    private static IEnumerable<KeyValuePair<string, SdkPiece[]>> Osi()
    {
        yield return One("osi/65a", Osi400SdkModules.Monitor65ASource, Osi400SdkModules.Assemble65A);
        yield return One("osi/boot", Osi400SdkModules.BootSource, Osi400SdkModules.AssembleBoot);
        yield return One(
            "osi/68a",
            Osi400SdkModules.Monitor68ASource,
            static path => Osi400SdkModules.Assemble68A(path, Osi400SdkModules.PromOrigin / Osi400Roms.PromSize));

        yield return One(
            "osi/68a2",
            Osi400SdkModules.Monitor68ASource,
            static path => Osi400SdkModules.Assemble68A(path, Osi400SdkModules.SecondPromOrigin / Osi400Roms.PromSize));

        static KeyValuePair<string, SdkPiece[]> One(string name, string source, Func<string, AssemblyResult> assemble) =>
            Whole(name, directory => Path.Join(Osi400SdkModules.SdkDirectory(directory), source), assemble);
    }
}
