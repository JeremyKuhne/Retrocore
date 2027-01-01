// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.AtariST;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The Atari STs' symbol files stand in for the sources of TOS, the boot ROM and the keyboard's ROM: the names, the
///  documentation, and a listing made from the ROM that is installed.
/// </summary>
[TestClass]
public sealed class StSymbolFileTests
{
    private static readonly string s_roms = StSdkModules.RomDirectory;

    private static string s_withoutSources = "";

    /// <summary>
    ///  Copies the SDK's sources without the ROMs'.
    /// </summary>
    /// <param name="context">The test context.</param>
    [ClassInitialize]
    public static void Initialize(TestContext context)
    {
        _ = context;
        string[] left = ["Tos.", "BootRom.", "IntelligentKeyboard."];
        s_withoutSources = SymbolFileChecks.CopyWithoutSources(
            s_roms,
            name => left.Any(start => name.StartsWith(start, StringComparison.Ordinal)));
    }

    /// <summary>
    ///  Removes the copy.
    /// </summary>
    [ClassCleanup]
    public static void Cleanup() => Directory.Delete(s_withoutSources, recursive: true);

    /// <summary>
    ///  The symbol files are what <c>--symbols</c> makes of the sources now, and have no bytes.
    /// </summary>
    [TestMethod]
    public void SymbolFilesFollowTheSources() => SymbolFileChecks.FollowTheSources(
        "atarist",
        Path.Join(s_roms, "Symbols"),
        "src/Retrocore.Machines.AtariST/Roms/Symbols");

    /// <summary>
    ///  The symbol files pass the editor's lint without the sources, and so do the sources that are left.
    /// </summary>
    [TestMethod]
    public void DocumentationIsCleanWithoutTheSources() => SymbolFileChecks.AreClean(s_withoutSources, files: 9);

    /// <summary>
    ///  With no source, each system ROM and the keyboard's have their names, at the source's addresses, and listings.
    /// </summary>
    /// <param name="model">The launch's model.</param>
    /// <param name="tos">The launch's TOS.</param>
    /// <param name="file">The system ROM's listing.</param>
    /// <param name="instruction">An instruction or a word in it that has a name.</param>
    [TestMethod]
    [DataRow("st", "1.00", "Tos.Tos100.asm", ".dbyt $F000 | ::GemCall::PlaceText")]
    [DataRow("st", "1.02", "Tos.Tos102.asm", ".dbyt $F000 | ::GemCall::PlaceText")]
    [DataRow("st", "1.04", "Tos.Tos104.asm", ".dbyt $F000 | ::GemCall::PlaceText")]
    [DataRow("ste", "1.06", "Tos.Tos106.asm", "jsr [HideMouse]")]
    [DataRow("ste", "1.62", "Tos.Tos162.asm", "jsr [HideMouse]")]
    [DataRow("megaste", "2.05", "Tos.Tos205.asm", "jsr [HideMouse]")]
    [DataRow("megaste", "2.06", "Tos.Tos206.asm", "jsr [HideMouse]")]
    [DataRow("st", "boot", "BootRom.StBootRom.asm", " CopyBlock ")]
    public void AMachineWithoutSourcesHasNamesAndListings(string model, string tos, string file, string instruction)
    {
        using StDebugTarget target = StDebugTarget.Launch(new() { ["roms"] = "sdk", ["model"] = model, ["tos"] = tos });
        DebugInfo debug = new(), full = new();
        target.AddSdkModules(debug, s_withoutSources);
        target.AddSdkModules(full, directory: null);
        debug.Notices.Should().BeEmpty();

        SourceMapModule[] listings = [.. debug.Modules.OfType<SourceMapModule>()];
        SourceMapModule[] sources = [.. full.Modules.OfType<SourceMapModule>()];
        listings.Should().HaveCount(2);
        sources.Should().HaveCount(2);
        foreach ((SourceMapModule listing, SourceMapModule source) in listings.Zip(sources))
        {
            listing.Area.Should().Be(source.Area);
            source.Labels.Where(label => !label.Name.Contains("::", StringComparison.Ordinal)).Except(listing.Labels)
                .Should().BeEmpty();
        }

        StBus bus = target.Machine.Bus;
        int origin = (int)target.Machine.Model.TosAddress;
        string[] lines = SymbolFileChecks.CheckListing(debug, StMemoryArea.Rom, file, bus.Rom, origin);
        lines.Should().Contain(line => line.Contains(instruction, StringComparison.Ordinal));
        lines.Should().NotContain(line => line.Contains("[GemCall::", StringComparison.Ordinal), "a call's number is no address");
        lines.Should().Contain(line => line.Contains(tos == "boot" ? "[ScreenHigh]" : "[SoundSelect]", StringComparison.Ordinal));
        if (tos != "boot") { lines.Should().Contain(line => line.Contains("[_hz_200]", StringComparison.Ordinal)); }
        if (tos == "2.06") { lines.Should().Contain(line => line.Contains("[IdeControl]", StringComparison.Ordinal)); }

        string[] keyboard = SymbolFileChecks.CheckListing(
            debug,
            StDebugArea.Keyboard,
            "IntelligentKeyboard.StKeyboard.asm",
            StRoms.Keyboard,
            StSdkModules.KeyboardOrigin);

        keyboard.Should().Contain(line => line.Contains("jsr QueueReport", StringComparison.Ordinal));
        keyboard.Should().Contain(line => line.Contains("staa TimerStatus", StringComparison.Ordinal));
    }

    /// <summary>
    ///  Another edition of a TOS has no listing, as the names are only for the ROM they were made from, but it has the
    ///  system's variables.
    /// </summary>
    [TestMethod]
    public void AnotherEditionHasOnlyTheVariables()
    {
        byte[] rom = StSdkModules.BuildTos(directory: null, StDebugTarget.DefaultTos);
        rom[^1] ^= 1;
        string folder = Directory.CreateTempSubdirectory("retrocore-tos-").FullName;
        try
        {
            File.WriteAllBytes(Path.Join(folder, "tos104.bin"), rom);
            using StDebugTarget target = StDebugTarget.Launch(new() { ["romDirectory"] = folder });
            DebugInfo debug = new();
            target.AddSdkModules(debug, s_withoutSources);
            SourceMapModule[] modules = [.. debug.Modules.OfType<SourceMapModule>()];
            modules.Should().HaveCount(2);
            modules[1].Labels.Should().BeEmpty();
            modules[1].AddressConstants.Should().Contain(name => name.Name == "_v_bas_ad");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A source in the user's folder of sources is used in place of the SDK's.
    /// </summary>
    /// <param name="tos">The launch's TOS.</param>
    /// <param name="source">The source.</param>
    [TestMethod]
    [DoNotParallelize]
    [DataRow("1.04", "Tos.asm")]
    [DataRow("boot", "BootRom.asm")]
    [DataRow("1.04", "IntelligentKeyboard.asm")]
    public void AUsersSourceTakesTheSdksPlace(string tos, string source)
    {
        using StDebugTarget target = StDebugTarget.Launch(new JsonObject { ["roms"] = "sdk", ["tos"] = tos });
        try
        {
            string own = SymbolFileChecks.PutUsersSource(Path.Join(s_roms, source));
            DebugInfo debug = new();
            target.AddSdkModules(debug, directory: null);
            debug.Notices.Should().ContainSingle().Which.Should().Contain(own).And.Contain("It builds exactly this ROM.");
        }
        finally
        {
            Directory.Delete(SdkFiles.UserFolder, recursive: true);
        }
    }

    /// <summary>
    ///  A project's names are those of the TOS that its machine starts with, and then of the nearest version.
    /// </summary>
    /// <param name="machine">The project's machine.</param>
    /// <param name="variant">Its ROM's variant.</param>
    /// <param name="next">The variant looked in next.</param>
    [TestMethod]
    [DataRow("atarist", "Tos104", "Tos106")]
    [DataRow("megast", "Tos104", "Tos102")]
    [DataRow("stacy", "Tos104", "Tos106")]
    [DataRow("atariste", "Tos162", "Tos106")]
    [DataRow("megaste", "Tos206", "Tos205")]
    public void AProjectsNamesAreItsMachines(string machine, string variant, string next)
    {
        RomSymbolSet.VariantFor(machine).Should().Be(variant);
        RomSymbolSet.Order(variant, variant).Should().Be(0);
        StSdkModules.Symbols.Variants.Should().OnlyContain(
            other => other == variant || RomSymbolSet.Order(next, variant) <= RomSymbolSet.Order(other, variant));
    }
}
