// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;

namespace Retrocore.Hosting.Roms;

internal static partial class SdkRoms
{
    private static IEnumerable<KeyValuePair<string, SdkPiece[]>> Acorn()
    {
        yield return One("acorn/mos", BbcSdkModules.MosSource, BbcSdkModules.AssembleMos);
        yield return One("acorn/basic", BbcSdkModules.BasicSource, BbcSdkModules.AssembleBasic);
        yield return One("acorn/dnfs", BbcSdkModules.DnfsSource, BbcSdkModules.AssembleDnfs);
        yield return One("acorn/characters", BbcSdkModules.CharacterSource, BbcSdkModules.AssembleCharacters);

        static KeyValuePair<string, SdkPiece[]> One(string name, string source, Func<string, AssemblyResult> assemble) => new(
            name,
            [
                new(new(
                    directory => [Path.Join(BbcSdkModules.SdkDirectory(directory), source)],
                    directory => assemble(BbcSdkModules.SdkDirectory(directory)).Sections[0].Bytes.ToArray()))
            ]);
    }
}
