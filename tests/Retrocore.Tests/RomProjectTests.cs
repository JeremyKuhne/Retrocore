// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Debug.Language;
using Retrocore.Hosting;
using Retrocore.Hosting.Roms;
using Retrocore.Machines.Apple2;

namespace Retrocore.Tests;

/// <summary>
///  ROMs that an SDK folder's <c>retrocore.json</c> builds: with only its changed files there, a machine runs the ROM, the
///  debugger shows the folder's source, and the editor analyzes it.
/// </summary>
[TestClass]
[DoNotParallelize]
public sealed class RomProjectTests
{
    private const string Live = "my-fixes/firmware";
    private const string Changed = "Roms/Apple2/System/Monitor/Commands.asm";
    private const int SetNormal = 0xFE84;

    private string _folder = "";

    /// <summary>
    ///  Makes an SDK folder with one changed file of the enhanced IIe's Monitor, whose title is another.
    /// </summary>
    [TestInitialize]
    public void Initialize()
    {
        _folder = Directory.CreateTempSubdirectory("retrocore-sdk-").FullName;
        Describe();
        string source = File.ReadAllText(Path.Join(SdkModules.SdkDirectory, Changed));
        Write(source.Replace("\"Apple //e\"", "\"My II //e\"", StringComparison.Ordinal));
    }

    /// <summary>
    ///  Removes the folder.
    /// </summary>
    [TestCleanup]
    public void Cleanup() => Directory.Delete(_folder, recursive: true);

    /// <summary>
    ///  A machine that chooses the ROM runs what the sources build now, and its routines are the folder's file's in the
    ///  debugger, where other files' are the SDK's.
    /// </summary>
    [TestMethod]
    public void ALiveRomDebugsInItsOwnSource()
    {
        byte[] sdk = SdkModules.BuildRoms(Apple2Model.IIeEnhanced).System.ToArray();
        using Apple2DebugTarget target = Launch([new(_folder), new(Path: null)]);
        byte[] built = target.RomSelections[0].Read("ef");
        Enumerable.Range(0, built.Length).Count(index => built[index] != sdk[0x2000 + index]).Should().BeInRange(1, 9, "only the title changed");

        DebugInfo debug = new();
        target.AddSdkModules(debug, directory: null);
        Apple2TestMemory memory = new(new Apple2Bus(SdkModules.BuildRoms(Apple2Model.IIeEnhanced)));
        debug.Position(memory, SetNormal)?.Chain[^1].Path.Should().Be(Path.GetFullPath(Path.Join(_folder, Changed)));
        debug.Position(memory, 0xFC58)?.Chain[^1].Path.Should().Be(
            Path.GetFullPath(Path.Join(SdkModules.SdkDirectory, "Roms/Apple2/System/Monitor/Screen.asm")));
    }

    /// <summary>
    ///  A ROM with errors, one of a folder that is off, and one that the folder doesn't build are missing and say why.
    /// </summary>
    [TestMethod]
    public void ARomThatCantBeBuiltSaysWhy()
    {
        Problem([new(_folder, IsOn: false)]).Should().Contain($"no SDK folder that is switched on builds {Live}");
        Write(File.ReadAllText(Path.Join(_folder, Changed)) + "\n    notAnInstruction\n");
        Problem([new(_folder)]).Should().Contain("can't be built: Commands.asm(");
        File.WriteAllText(Path.Join(_folder, RomProject.FileName), "{ not JSON");
        Touch();
        RomProject.In(_folder)?.Problem.Should().NotBeNull();
        Problem([new(_folder)]).Should().Contain($"builds {Live}");

        string Problem(RomPlace[] places)
        {
            Action launch = () => Launch([.. places, new(Path: null)]).Dispose();
            return launch.Should().Throw<MissingRomsException>().Which.Message;
        }
    }

    /// <summary>
    ///  A target that says what it builds supplies that ROM, until its source builds something else.
    /// </summary>
    [TestMethod]
    public void ADeclaredHashIsChecked()
    {
        RomEntry known = RomCatalog.BuiltIn.Roms.Single(rom => rom.Id == "342-0303-A");
        Describe(known.Key.Sha256);
        RomFolderSource source = new(_folder, new RomScanner(RomCatalog.BuiltIn.Sizes));
        source.Find(known).Should().BeNull("the title is another");
        File.Copy(Path.Join(SdkModules.SdkDirectory, Changed), Path.Join(_folder, Changed), overwrite: true);
        RomKey.Of(source.Find(known)?.Read() ?? []).Should().Be(known.Key);
    }

    /// <summary>
    ///  The folder's one file, which alone is only a part of the Monitor, is analyzed in the ROM it is part of, as it is
    ///  typed.
    /// </summary>
    /// <returns>A task.</returns>
    [TestMethod]
    public async Task TheEditorAnalyzesAChangedFileInItsRom()
    {
        string path = Path.GetFullPath(Path.Join(_folder, Changed));
        string text = File.ReadAllText(path);
        RecordingLanguageClient client = new();
        LanguageWorkspace workspace = new(client);
        workspace.Update(path, text);
        SourceAnalysis analysis = await workspace.AnalysisOfAsync(path, CancellationToken.None)
            ?? throw new AssertFailedException("The source has no analysis.");

        analysis.Root.Should().EndWith($"my-fixes.firmware.1{ProjectSources.Extension}");
        analysis.Members.Should().Contain(path);
        analysis.Result.Success.Should().BeTrue(string.Join(Environment.NewLine, analysis.Result.Diagnostics.Select(error => error.Message)));

        workspace.Update(path, text + "\n    notAnInstruction\n");
        await workspace.IdleAsync(path, CancellationToken.None);
        (await client.Wait(DocumentUri.FromFileSystemPath(path), _ => true)).Should().Contain(error => error.Code == "RETROCOREASM001");
    }

    private static Apple2DebugTarget Launch(RomPlace[] places)
    {
        JsonObject chips = new() { ["apple2-iie-enhanced/ef"] = new JsonObject { ["sdk"] = Live } };
        JsonObject args = new()
        {
            ["model"] = "iie-enhanced",
            ["roms"] = new JsonObject { ["chips"] = chips },
        };

        LaunchRoms.WithPlaces(args, places);
        return Apple2DebugTarget.Launch(args);
    }

    private void Write(string text)
    {
        string path = Path.Join(_folder, Changed);
        Directory.CreateDirectory(Path.GetDirectoryName(path) ?? "");
        File.WriteAllText(path, text);
    }

    private void Describe(string? sha256 = null)
    {
        string hash = sha256 is null ? "" : $"\"sha256\": \"{sha256}\",";
        File.WriteAllText(Path.Join(_folder, RomProject.FileName), $$"""
            { "sdk": "1", "name": "my-fixes", "cpu": "6502", "targets": { "firmware": {
                "kind": "rom", "title": "My EF ROM", "fits": ["apple2-iie/ef"], {{hash}}
                "sources": [
                    "<Roms/Apple2/AppleSoft/AppleSoft.asm>",
                    { "path": "<Roms/Apple2/System/Monitor.asm>", "address": "$F800" }
                ],
                "defines": { "ENHNCD": true, "ENHANCED": 1, "MONITOR": "$2" } } } }
            """);

        Touch();
    }

    // Its date is what says that the file changed, and two writes can have one date.
    private void Touch()
    {
        string path = Path.Join(_folder, RomProject.FileName);
        File.SetLastWriteTimeUtc(path, DateTime.UtcNow.AddSeconds(Random.Shared.Next(10, 100_000)));
    }
}
