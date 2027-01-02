// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Ti99;

namespace Retrocore.Hosting.Roms;

internal static partial class SdkRoms
{
    private static IEnumerable<KeyValuePair<string, SdkPiece[]>> Ti99()
    {
        const int Half = Ti99Bus.RomSize / 2;
        foreach ((string name, Ti99Model model) in ((string, Ti99Model)[])[("4a", Ti99Model.Ti994A), ("4", Ti99Model.Ti994)])
        {
            // The console's ROM is in two chips, each with one byte of every word.
            SdkImage console = new(
                directory => [Source(directory, Ti99SdkModules.ConsoleSource)],
                directory =>
                {
                    byte[] words = Ti99SdkModules.AssembleConsole(Source(directory, Ti99SdkModules.ConsoleSource), model)
                        .Sections[0].Bytes.ToArray();

                    return [.. words.Where((_, index) => index % 2 == 0), .. words.Where((_, index) => index % 2 == 1)];
                });

            yield return new($"ti99/{name}-rom-even", [new(console, 0, Half)]);
            yield return new($"ti99/{name}-rom-odd", [new(console, Half, Half)]);
            yield return One($"ti99/{name}-grom0", Ti99SdkModules.MonitorSource, path => Ti99SdkModules.AssembleMonitor(path, model));
            SdkImage basic = From(Ti99SdkModules.BasicSource, path => Ti99SdkModules.AssembleBasic(path, model));
            yield return new($"ti99/{name}-grom1", [new(basic, 0, Tmc0430.Size)]);
            yield return new($"ti99/{name}-grom2", [new(basic, Tmc0430.Space, Tmc0430.Size)]);
        }

        yield return One(
            "ti99/4qi-grom0",
            Ti99SdkModules.MonitorSource,
            static path => Ti99SdkModules.AssembleMonitor(path, Ti99Model.Ti994QI));

        const int Chip = Ti99PeripheralCard.DsrSpace / 2;
        SdkImage disk = From(Ti99SdkModules.DiskSource, Ti99SdkModules.AssembleDisk);
        yield return new("ti99/disk-low", [new(disk, 0, Chip)]);
        yield return new("ti99/disk-high", [new(disk, Chip, Chip)]);
        foreach (int year in Ti99SdkModules.CorCompVersions.ToArray())
        {
            SdkImage corComp = From(Ti99SdkModules.CorCompSource, path => Ti99SdkModules.AssembleCorComp(path, year));
            yield return new($"ti99/corcomp-{year}-first", [new(corComp, 0, Ti99PeripheralCard.DsrSpace)]);
            yield return new($"ti99/corcomp-{year}-second", [new(corComp, Ti99PeripheralCard.DsrSpace)]);
        }

        yield return One("ti99/myarc", Ti99SdkModules.MyarcSource, Ti99SdkModules.AssembleMyarc);
        yield return One("ti99/myarc-hfdc", Ti99SdkModules.HfdcSource, Ti99SdkModules.AssembleHfdc);
        yield return One("ti99/rs232", Ti99SdkModules.Rs232Source, Ti99SdkModules.AssembleRs232);

        SdkImage speech = From(Ti99SdkModules.SpeechSource, Ti99SdkModules.AssembleSpeech);
        yield return new("ti99/speech-first", [new(speech, 0, Ti99SpeechSynthesizer.RomSize)]);
        yield return new("ti99/speech-second", [new(speech, Ti99SpeechSynthesizer.RomSize)]);

        // The card's ROMs and then its GROMs, each of which has a part of both sources.
        SdkImage pcode = new(
            static directory =>
                [Source(directory, Ti99SdkModules.PcodeInterpreterSource), Source(directory, Ti99SdkModules.PcodeSystemSource)],
            static directory =>
            {
                Ti99PcodeCard card = Ti99SdkModules.BuildPcodeCard(directory);
                return [.. card.DsrRom.Span, .. card.PagedRom.Span, .. card.Groms.SelectMany(grom => grom.Contents[..Tmc0430.Size].ToArray())];
            });

        const int Roms = Ti99PcodeCard.RomSize + Ti99PcodeCard.PagedRomSize;
        yield return new("ti99/pcode-rom0", [new(pcode, 0, Ti99PcodeCard.RomSize)]);
        yield return new("ti99/pcode-rom1", [new(pcode, Ti99PcodeCard.RomSize, Ti99PcodeCard.PagedRomSize)]);
        for (int grom = 0; grom < Ti99PcodeCard.GromCount; grom++)
        {
            yield return new($"ti99/pcode-grom{grom}", [new(pcode, Roms + (grom * Tmc0430.Size), Tmc0430.Size)]);
        }

        static KeyValuePair<string, SdkPiece[]> One(string name, string source, Func<string, AssemblyResult> assemble) =>
            new(name, [new(From(source, assemble))]);

        static SdkImage From(string source, Func<string, AssemblyResult> assemble) =>
            Image(directory => Source(directory, source), assemble);

        static string Source(string? directory, string source) => Path.Join(Ti99SdkModules.SourceDirectory(directory), source);
    }
}
