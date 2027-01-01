// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Lisa;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The Lisa's symbol file stands in for its boot ROM's source: the names, the documentation, and a listing made from the
///  ROM that is installed.
/// </summary>
[TestClass]
public sealed class LisaSymbolFileTests
{
    private const int Origin = 0xFE_0000;
    private const uint Entry = 0xFE_0080;

    private static readonly string s_roms = LisaDebugTarget.SourceFolder(directory: null);

    private static string s_withoutSources = "";

    /// <summary>
    ///  Copies the SDK's sources without the boot ROM's.
    /// </summary>
    /// <param name="context">The test context.</param>
    [ClassInitialize]
    public static void Initialize(TestContext context)
    {
        _ = context;
        s_withoutSources = SymbolFileChecks.CopyWithoutSources(s_roms, name => name.StartsWith("BootRom.", StringComparison.Ordinal));
    }

    /// <summary>
    ///  Removes the copy.
    /// </summary>
    [ClassCleanup]
    public static void Cleanup() => Directory.Delete(s_withoutSources, recursive: true);

    /// <summary>
    ///  The symbol file is what <c>--symbols</c> makes of the source now, and has no bytes.
    /// </summary>
    [TestMethod]
    public void SymbolFilesFollowTheSources() => SymbolFileChecks.FollowTheSources(
        "lisa",
        Path.Join(s_roms, "Symbols"),
        "src/Retrocore.Machines.Lisa/Roms/Symbols");

    /// <summary>
    ///  The symbol file and the chips' sources pass the editor's lint without the boot ROM's source.
    /// </summary>
    [TestMethod]
    public void DocumentationIsCleanWithoutTheSources() => SymbolFileChecks.AreClean(s_withoutSources, files: 1);

    /// <summary>
    ///  With no source, the boot ROM has its names and documentation, and a listing whose lines the debugger stops at. A
    ///  changed ROM has none.
    /// </summary>
    [TestMethod]
    public void TheBootRomWithoutItsSourceHasNamesAndAListing()
    {
        LisaDebugTarget target = LisaDebugTarget.Launch(new JsonObject { ["roms"] = "sdk" });
        DebugInfo debug = new();
        target.AddSdkModules(debug, s_withoutSources);
        byte[] rom = target.Machine.Bus.BootRom.ToArray();
        string[] lines = SymbolFileChecks.CheckListing(debug, LisaMemoryArea.Rom, "BootRom.LisaH.asm", rom, Origin);
        debug.Position(target, Entry).Should().NotBeNull();
        lines.Should().Contain(line => line.Contains("[BusErrorVector].W ", StringComparison.Ordinal));
        debug.Resolve("ScreenBase").Should().Be(0x110);
        debug.Label(target, Entry).Should().NotBeNull();

        rom[0x100] ^= 1;
        RomListing.Find(LisaDebugTarget.Symbols, s_withoutSources, "BootRom", rom, Origin, "M68000").Should().BeNull();
    }

    /// <summary>
    ///  A source in the user's folder of sources is used in place of the SDK's, with the SDK's files it includes. One that
    ///  does not assemble leaves the ROM to the SDK's.
    /// </summary>
    [TestMethod]
    [DoNotParallelize]
    public void AUsersSourceTakesTheSdksPlace()
    {
        LisaDebugTarget target = LisaDebugTarget.Launch(new JsonObject { ["roms"] = "sdk" });
        try
        {
            string root = SymbolFileChecks.PutUsersSource(Path.Join(s_roms, "BootRom.asm"));
            string kernel = SymbolFileChecks.PutUsersSource(Path.Join(s_roms, "BootRom.Kernel.asm"));
            Modules().Notices.Should().ContainSingle().Which.Should().Contain(root).And.Contain("It builds exactly this ROM.");
            Modules().Position(target, Entry)?.Chain[^1].Path.Should().Be(kernel);

            File.AppendAllText(kernel, "\n    notAnInstruction\n");
            Modules().Notices.Should().ContainSingle().Which.Should().Contain("doesn't assemble");
            Modules().Position(target, Entry)?.Chain[^1].Path.Should().Be(Path.Join(s_roms, "BootRom.Kernel.asm"));
        }
        finally
        {
            Directory.Delete(SdkFiles.UserFolder, recursive: true);
        }

        DebugInfo Modules()
        {
            DebugInfo debug = new();
            target.AddSdkModules(debug, directory: null);
            return debug;
        }
    }
}
