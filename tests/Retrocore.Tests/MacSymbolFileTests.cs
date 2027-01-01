// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Hosting;
using Retrocore.Machines.Macintosh;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The Macintosh's symbol files stand in for the sources of its ROMs: the names, the documentation, and a listing made
///  from the ROM that is installed.
/// </summary>
[TestClass]
public sealed class MacSymbolFileTests
{
    private const int Origin = 0x40_0000;

    private static readonly string s_roms = MacDebugTarget.SourceFolder(SdkModules.RomDirectory);

    private static string s_withoutSources = "";

    /// <summary>
    ///  Copies the SDK's sources without the ROMs'.
    /// </summary>
    /// <param name="context">The test context.</param>
    [ClassInitialize]
    public static void Initialize(TestContext context)
    {
        _ = context;
        string[] left = ["PlusRom.", "Rom64K.", "SeRom."];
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
        "macintosh",
        Path.Join(s_roms, "Symbols"),
        "src/Retrocore.Machines.Macintosh/Roms/Symbols");

    /// <summary>
    ///  The symbol files pass the editor's lint without the sources, and so do the sources that are left.
    /// </summary>
    [TestMethod]
    public void DocumentationIsCleanWithoutTheSources() => SymbolFileChecks.AreClean(s_withoutSources, files: 6);

    /// <summary>
    ///  With no source, each ROM has its names and a listing, with the system's calls and variables by name.
    /// </summary>
    /// <param name="model">The launch's model.</param>
    /// <param name="version">The Macintosh Plus's revision, or 0.</param>
    /// <param name="file">The listing.</param>
    [TestMethod]
    [DataRow(nameof(MacModel.MacPlus), 1, "PlusRom.MacPlus1.asm")]
    [DataRow(nameof(MacModel.MacPlus), 2, "PlusRom.MacPlus1.asm")]
    [DataRow(nameof(MacModel.MacPlus), 3, "PlusRom.MacPlus3.asm")]
    [DataRow(nameof(MacModel.Mac128K), 0, "Rom64K.Mac128K.asm")]
    [DataRow(nameof(MacModel.Mac512K), 0, "Rom64K.Mac128K.asm")]
    [DataRow(nameof(MacModel.MacSE), 0, "SeRom.MacSE.asm")]
    [DataRow(nameof(MacModel.MacSEFdhd), 0, "SeRom.MacSEFdhd.asm")]
    [DataRow(nameof(MacModel.MacClassic), 0, "SeRom.MacClassic.asm")]
    public void ARomWithoutItsSourceHasNamesAndAListing(string model, int version, string file)
    {
        MacModel machine = (MacModel)(typeof(MacModel).GetProperty(model)?.GetValue(obj: null) ?? throw new AssertFailedException(model));
        string source = Path.Join(s_roms, $"{file.Split('.')[0]}.asm");
        AssemblyResult built = machine.IsSE
            ? MacDebugTarget.AssembleSeRom(source, machine)
            : version != 0
                ? MacDebugTarget.AssemblePlusRom(source, version)
                : MacDebugTarget.AssembleRom64K(source, model == nameof(MacModel.Mac128K) ? 128 : 512);

        byte[] rom = MacDebugTarget.RomBytes(built).ToArray();
        DebugInfo debug = new();
        using (MacDebugTarget target = new(new MacintoshMachine(machine, rom, transceiver: machine.IsSE ? new byte[0x400] : [])))
        {
            target.AddSdkModules(debug, s_withoutSources);
        }

        string[] lines = SymbolFileChecks.CheckListing(
            debug,
            MacMemoryArea.Rom,
            file,
            rom,
            Origin,
            machine.IsClassic ? MacDebugTarget.ClassicDiskAddresses : []);

        lines.Should().Contain(line => line.Contains(".dbyt ::Traps::", StringComparison.Ordinal));
        lines.Should().Contain(line => line.Contains("[TheZone].W", StringComparison.Ordinal));
    }

    /// <summary>
    ///  A source in the user's folder of sources is used in place of the SDK's.
    /// </summary>
    [TestMethod]
    [DoNotParallelize]
    public void AUsersSourceTakesTheSdksPlace()
    {
        using MacDebugTarget target = MacDebugTarget.Launch(new JsonObject { ["roms"] = "sdk", ["model"] = "mac512k" });
        try
        {
            string root = SymbolFileChecks.PutUsersSource(Path.Join(s_roms, "Rom64K.asm"));
            DebugInfo debug = new();
            target.AddSdkModules(debug, directory: null);
            debug.Notices.Should().ContainSingle().Which.Should().Contain(root).And.Contain("It builds exactly this ROM.");
        }
        finally
        {
            Directory.Delete(SdkFiles.UserFolder, recursive: true);
        }
    }
}
