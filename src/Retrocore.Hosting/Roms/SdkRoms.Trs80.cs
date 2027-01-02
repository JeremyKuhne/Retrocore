// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Machines.Kaypro;
using Retrocore.Machines.Trs80Model100;

namespace Retrocore.Hosting.Roms;

internal static partial class SdkRoms
{
    private static IEnumerable<KeyValuePair<string, SdkPiece[]>> Trs80()
    {
        const int Chip = 0x1000;
        foreach (int revision in (int[])[12, 13])
        {
            SdkImage level2 = From("Level2.asm", path => Trs80SdkModules.AssembleLevel2(path, revision));
            yield return new($"trs80/level2-{revision}-a", [new(level2, 0, Chip)]);
            yield return new($"trs80/level2-{revision}-b", [new(level2, Chip, Chip)]);
            yield return new($"trs80/level2-{revision}-c", [new(level2, 2 * Chip, Chip)]);
        }

        yield return One("trs80/level1", "Level1.asm", path => Trs80SdkModules.AssembleLevel1(path));
        yield return One("trs80/characters", "CharacterGenerator.asm", Trs80SdkModules.AssembleCharacterGenerator);
        yield return One("trs80/characters-kit", "CharacterGeneratorKit.asm", Trs80SdkModules.AssembleCharacterGenerator);

        // The Model III has three chips, of which its revision B and the Model 4 have another third.
        SdkImage model3 = System(3, 'C');
        yield return new("trs80/model3-a", [new(model3, 0, 2 * Chip)]);
        yield return new("trs80/model3-b", [new(model3, 2 * Chip, Chip)]);
        yield return new("trs80/model3-c", [new(model3, 3 * Chip, Chip / 2)]);
        yield return new("trs80/model3-c-b", [new(System(3, 'B'), 3 * Chip, Chip / 2)]);
        yield return new("trs80/model4-c", [new(System(4, 'C'), 3 * Chip, Chip / 2)]);
        yield return One("trs80/model3-level1", "Level1.asm", path => Trs80SdkModules.AssembleLevel1(path, model: 3));
        yield return One("trs80/model3-characters", "Model3CharacterGenerator.asm", path => Trs80SdkModules.AssembleModel3CharacterGenerator(path, model4P: false));
        yield return One("trs80/model4p", "Model4PBoot.asm", Trs80SdkModules.AssembleModel4PBoot);
        yield return One("trs80/model4p-characters", "Model3CharacterGenerator.asm", path => Trs80SdkModules.AssembleModel3CharacterGenerator(path, model4P: true));
        foreach ((int version, bool fill11Be) in Trs80SdkModules.Model2BootVersions)
        {
            yield return One(
                $"trs80/model2-{version}{(fill11Be ? "-filled" : "")}",
                "Model2Boot.asm",
                path => Trs80SdkModules.AssembleModel2Boot(path, version, fill11Be));
        }

        yield return One("trs80/model2-characters", "Model2CharacterGenerator.asm", Trs80SdkModules.AssembleModel2CharacterGenerator);
        foreach ((string name, Trs80Model100Variant model) in
            ((string, Trs80Model100Variant)[])[("model100", Trs80Model100Variant.Model100), ("tandy102", Trs80Model100Variant.Tandy102)])
        {
            yield return Whole(
                $"trs80/{name}",
                directory => Path.Join(Trs80Model100SdkModules.SourceDirectory(directory), Trs80Model100SdkModules.Source),
                path => Trs80Model100SdkModules.Assemble(path, model));
        }

        static SdkImage System(int model, char romC) =>
            From("Model3.asm", path => Trs80SdkModules.AssembleModel3(path, model, romC));

        static KeyValuePair<string, SdkPiece[]> One(string name, string source, Func<string, AssemblyResult> assemble) =>
            new(name, [new(From(source, assemble))]);

        static SdkImage From(string source, Func<string, AssemblyResult> assemble) =>
            Image(directory => Path.Join(Trs80SdkModules.SourceDirectory(directory), source), assemble);
    }

    private static IEnumerable<KeyValuePair<string, SdkPiece[]>> Kaypro()
    {
        yield return One("kaypro/monitor-2", KayproSdkModules.MonitorSource, path => KayproSdkModules.AssembleMonitor(path));
        yield return One("kaypro/monitor-4", KayproSdkModules.MonitorSource, path => KayproSdkModules.AssembleMonitor(path, KayproModel.Kaypro4));
        yield return One("kaypro/characters", KayproSdkModules.CharacterGeneratorSource, KayproSdkModules.AssembleCharacterGenerator);

        static KeyValuePair<string, SdkPiece[]> One(string name, string source, Func<string, AssemblyResult> assemble) =>
            Whole(name, directory => Path.Join(KayproSdkModules.SourceDirectory(directory), source), assemble);
    }
}
