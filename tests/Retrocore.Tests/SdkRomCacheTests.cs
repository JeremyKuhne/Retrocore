// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Hosting;

namespace Retrocore.Tests;

/// <summary>
///  Checks the ROMs that Desktop keeps in its folder for later runs.
/// </summary>
[TestClass]
public sealed class SdkRomCacheTests
{
    private const string Including = "Start:\n    lda #$01\n.include \"Body.asm\"\n";

    /// <summary>
    ///  A kept ROM comes back in another run with its sections, and its names when they were asked for.
    /// </summary>
    /// <param name="symbols">Whether the build asked for the names.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void AKeptRomComesBack(bool symbols)
    {
        InFolder(folder =>
        {
            SdkRomCache cache = new(folder, "program");
            (AssemblySource source, AssemblyResult built) = Build(folder, "    rts\n", symbols, cache);
            Assert.IsNotEmpty(built.SourceMap);

            SdkRomCache later = new(folder, "program");
            SdkRomImage kept = later.Find(KeyOf(source), symbols, source) ?? throw new AssertFailedException("Not kept.");
            Assert.HasCount(1, kept.Result.Sections);
            Assert.AreEqual(built.Sections[0].Origin, kept.Result.Sections[0].Origin);
            Assert.AreEqual(built.Sections[0].Name, kept.Result.Sections[0].Name);
            CollectionAssert.AreEqual(built.Sections[0].Bytes.ToArray(), kept.Result.Sections[0].Bytes.ToArray());
            Assert.AreEqual(symbols, kept.Result.Symbols.ContainsKey("Start"));
            Assert.IsNull(new SdkRomCache(folder, "program").Find(KeyOf(source), !symbols, source));
        });
    }

    /// <summary>
    ///  An edit to the source or to one it includes builds the ROM again, whatever the file's time says.
    /// </summary>
    [TestMethod]
    public void AnEditedSourceIsBuiltAgain()
    {
        InFolder(folder =>
        {
            SdkRomCache cache = new(folder, "program");
            (AssemblySource source, _) = Build(folder, "    rts\n", symbols: false, cache);
            Assert.IsNotNull(cache.Find(KeyOf(source), symbols: false, source));
            Assert.IsNull(cache.Find(KeyOf(source), symbols: false, new AssemblySource(Including + "    nop\n", source.Path)));

            string body = Path.Join(folder, "Body.asm");
            DateTime time = File.GetLastWriteTimeUtc(body);
            File.WriteAllText(body, "    nop\n");
            File.SetLastWriteTimeUtc(body, time);
            Assert.IsNull(cache.Find(KeyOf(source), symbols: false, source));
        });
    }

    /// <summary>
    ///  Another program's ROMs are not used, and go when this one keeps its first; other folders stay.
    /// </summary>
    [TestMethod]
    public void AnotherProgramsRomsGo()
    {
        InFolder(folder =>
        {
            string mine = Directory.CreateDirectory(Path.Join(folder, "mine")).FullName;
            (AssemblySource source, _) = Build(folder, "    rts\n", symbols: false, new(folder, "old"));
            SdkRomCache updated = new(folder, "new");
            Assert.IsNull(updated.Find(KeyOf(source), symbols: false, source));
            Assert.IsNotNull(new SdkRomCache(folder, "old").Find(KeyOf(source), symbols: false, source));

            Build(folder, "    rts\n", symbols: false, updated);
            Assert.IsNotNull(updated.Find(KeyOf(source), symbols: false, source));
            Assert.IsNull(new SdkRomCache(folder, "old").Find(KeyOf(source), symbols: false, source));
            Assert.IsTrue(Directory.Exists(mine));
        });
    }

    /// <summary>
    ///  A damaged file is a ROM that was not kept.
    /// </summary>
    [TestMethod]
    public void ADamagedRomIsBuiltAgain()
    {
        InFolder(folder =>
        {
            SdkRomCache cache = new(folder, "program");
            (AssemblySource source, _) = Build(folder, "    rts\n", symbols: true, cache);
            string kept = Directory.GetFiles(folder, "*.rom", SearchOption.AllDirectories).Single();
            byte[] bytes = File.ReadAllBytes(kept);
            byte[] changed = [.. bytes];
            changed[^1] ^= 1;
            foreach (byte[] damaged in new byte[][] { [], bytes[..10], bytes[..^1], changed })
            {
                File.WriteAllBytes(kept, damaged);
                Assert.IsNull(cache.Find(KeyOf(source), symbols: true, source));
            }

            File.WriteAllBytes(kept, bytes);
            Assert.IsNotNull(cache.Find(KeyOf(source), symbols: true, source));
        });
    }

    /// <summary>
    ///  Where nothing can be written, as in a program's folder the user may only read, ROMs build and are not kept.
    /// </summary>
    [TestMethod]
    public void RomsBuildWhereNothingCanBeKept()
    {
        InFolder(folder =>
        {
            string blocked = Path.Join(folder, "blocked");
            File.WriteAllText(blocked, "");
            SdkRomCache cache = new(blocked, "program");
            (AssemblySource source, AssemblyResult built) = Build(folder, "    rts\n", symbols: false, cache);
            Assert.IsTrue(built.Success);
            Assert.IsNull(cache.Find(KeyOf(source), symbols: false, source));
        });
    }

    /// <summary>
    ///  A program or archive that changes in its folder has another stamp, and other files don't matter.
    /// </summary>
    [TestMethod]
    public void TheStampFollowsTheProgramAndItsArchive()
    {
        InFolder(folder =>
        {
            string program = Path.Join(folder, "retrocore-desktop.exe");
            string archive = Path.Join(folder, SdkArchive.FileName);
            File.WriteAllText(program, "1");
            string first = SdkRomCache.Stamp(folder);
            File.WriteAllText(Path.Join(folder, "retrocore-notes.txt"), "1");
            Assert.AreEqual(first, SdkRomCache.Stamp(folder));
            File.WriteAllText(archive, "1");
            string second = SdkRomCache.Stamp(folder);
            Assert.AreNotEqual(first, second);
            File.SetLastWriteTimeUtc(program, DateTime.UtcNow.AddDays(1));
            Assert.AreNotEqual(second, SdkRomCache.Stamp(folder));
        });
    }

    // Builds the ROM and keeps it, as a launch without a debugger does.
    private static (AssemblySource Source, AssemblyResult Result) Build(
        string folder,
        string body,
        bool symbols,
        SdkRomCache cache)
    {
        File.WriteAllText(Path.Join(folder, "Body.asm"), body);
        AssemblySource source = new(Including, Path.Join(folder, "Rom.asm"));
        SdkRomImageInputs read = new(source, new SdkSourceResolver());
        AssemblyOptions options = new("mos6502", 0xD000, 0x1000)
        {
            TrimDefaultSection = true,
            Dialect = AssemblyDialect.Native
        };

        AssemblyOptions reading = options.WithSourceResolver(read, read.SelectDialect);
        AssemblyResult result = SourceBuild.AssembleForMachine(source, reading);
        Assert.IsTrue(result.Success, string.Join(" ", result.Diagnostics.Select(diagnostic => diagnostic.Message)));
        SdkRomImage image = read.ToImage(result, symbols) ?? throw new AssertFailedException("No image.");
        cache.Save(KeyOf(source), symbols, image);
        return (source, result);
    }

    private static SdkRomImageKey KeyOf(AssemblySource source) =>
        new(
            source.Path,
            "mos6502",
            0xD000,
            0x1000,
            Width: default,
            Trim: true,
            AllowsBanked: false,
            Fallback: null,
            Symbols: "",
            Limits: default);

    private static void InFolder(Action<string> action)
    {
        string folder = Directory.CreateDirectory(Path.Join(AppContext.BaseDirectory, $"rom-cache-{Guid.NewGuid():N}")).FullName;
        try
        {
            action(folder);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }
}
