// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Basic;
using Retrocore.Hosting;
using Retrocore.Media;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  Verifies that the debugger finds Business BASIC's invokable modules where <c>INVOKE</c> loads them, with everything
///  built from the SDK's sources.
/// </summary>
[TestClass]
public sealed class BusinessBasicModuleDebugTests
{
    private const int CodeFileType = 2;
    private const int BasicProgramType = 9;

    // The procedure INITVOLUMES, its name cut to 8 characters as Apple's file has it.
    private const string InitializeVolumes = "INITVOLU";

    /// <summary>
    ///  A source breakpoint in a module stops the first time the module runs, and again once another <c>INVOKE</c>
    ///  has moved it; a function breakpoint takes a name from a module that isn't loaded yet; and a module's names go
    ///  when <c>INVOKE</c> replaces it.
    /// </summary>
    /// <param name="version">BASIC's version, as its source's <c>VERSION</c> has it.</param>
    [TestMethod]
    [DataRow(110)]
    [DataRow(120)]
    [DataRow(123)]
    [DataRow(130)]
    public void BreakpointsFollowInvoke(int version)
    {
        string source = Path.GetFullPath(Path.Join(Modules, "ReadCrt.asm"));
        int line = Array.IndexOf(File.ReadAllLines(source), ".proc ReadCharacter") + 2;
        string image = Path.Join(Path.GetTempPath(), $"retrocore-modules-{Guid.NewGuid():N}.dsk");
        File.WriteAllBytes(image, Disk(
            version,
            "10 INVOKE\"READCRT.INV\":PERFORM READC(@V%)",
            "20 INVOKE\"TIMESET.INV\",\"READCRT.INV\":PERFORM READC(@V%)",
            "30 INVOKE\"VOLUMES.INV\":PERFORM INITVOLUMES",
            "40 GOTO 40"));

        try
        {
            using DapTestClient client = new();
            Launch(client, image, SosBootDiskTests.SdkDirectory);
            JsonObject set = client.Request("setBreakpoints", new JsonObject
            {
                ["source"] = new JsonObject { ["path"] = source },
                ["breakpoints"] = new JsonArray(new JsonObject { ["line"] = line })
            });

            First(set, "breakpoints").Bool("verified").Should().BeFalse("nothing is invoked yet");
            StopAtInitializeVolumes(client);
            client.Request("configurationDone", []);

            string first = StopIn("ReadCrt.asm", line);
            client.Request("continue", Of("threadId", 1));
            string second = StopIn("ReadCrt.asm", line);
            second.Should().NotBe(first, "TIMESET.INV is in its place now");

            client.Request("continue", Of("threadId", 1));
            StopIn("Volumes.asm", line: null);
            string failure = client.Fails("evaluate", Of("expression", "ReadCharacter"));
            failure.Should().Contain("ReadCharacter");

            // Waits for a stop, and gives the address it is at.
            string StopIn(string file, int? line)
            {
                client.Event("stopped", TimeSpan.FromSeconds(60)).String("reason").Should().Contain("breakpoint");
                JsonObject frame = First(client.Request("stackTrace", Of("threadId", 1)), "stackFrames");
                Path.GetFileName((frame["source"] as JsonObject)?.String("path")).Should().Be(file);
                if (line is { } expected) { frame.Int("line").Should().Be(expected); }
                return client.Request("evaluate", Of("expression", "PC")).String("result") ?? "";
            }
        }
        finally
        {
            File.Delete(image);
        }
    }

    /// <summary>
    ///  The machine runs on past a module whose source has errors, to a breakpoint in the next one.
    /// </summary>
    [TestMethod]
    public void ASourceWithErrorsDoesNotEndTheRun()
    {
        string folder = Path.Join(Path.GetTempPath(), $"retrocore-modules-{Guid.NewGuid():N}");
        try
        {
            string sdk = Apple3SdkModules.Directory(SosBootDiskTests.SdkDirectory);
            foreach (string file in Directory.GetFiles(sdk, "*", SearchOption.AllDirectories))
            {
                string copy = Path.Join(folder, "sdk", Path.GetRelativePath(sdk, file));
                Directory.CreateDirectory(Path.GetDirectoryName(copy) ?? folder);
                File.Copy(file, copy);
            }

            // Only the debugger reads this copy; the module on the disk is built from the good source.
            File.AppendAllText(Path.Join(folder, "sdk", "BusinessBasic", "Modules", "ReadCrt.asm"), "\n    lda NoSuchName\n");
            string image = Path.Join(folder, "modules.dsk");
            File.WriteAllBytes(image, Disk(
                123,
                "10 INVOKE\"READCRT.INV\":PERFORM READC(@V%)",
                "20 INVOKE\"VOLUMES.INV\":PERFORM INITVOLUMES",
                "30 GOTO 30"));

            using DapTestClient client = new();
            Launch(client, image, Path.Join(folder, "sdk"));
            StopAtInitializeVolumes(client);
            client.Request("configurationDone", []);
            client.Event("stopped", TimeSpan.FromSeconds(60)).String("reason").Should().Contain("breakpoint");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  The debugger knows each module by the name of its first procedure.
    /// </summary>
    [TestMethod]
    public void EverySourceIsKnownByItsFirstProcedure()
    {
        string[] files = [.. Directory.GetFiles(Modules, "*.asm")
            .Select(path => Path.GetFileNameWithoutExtension(path))
            .Where(name => name != "ModuleCalls")
            .Order(StringComparer.Ordinal)];

        BusinessBasicModules.Sources.Values.Order(StringComparer.Ordinal).Should().Equal(files);
        foreach ((string procedure, string source) in BusinessBasicModules.Sources)
        {
            string text = File.ReadAllText(Path.Join(Modules, $"{source}.asm"));
            text.Should().Contain("ProcedureRecord \"" + procedure + "\", 1,");
        }
    }

    private static void Launch(DapTestClient client, string image, string sdk)
    {
        client.Request("initialize", []);
        client.Request("launch", new JsonObject
        {
            ["machine"] = "apple3",
            ["sdkRoms"] = sdk,
            ["stopOnEntry"] = false,
            ["speed"] = "max",
            ["disks"] = new JsonArray(image)
        });

        client.Request("setExceptionBreakpoints", Of("filters", new JsonArray()));
    }

    private static void StopAtInitializeVolumes(DapTestClient client) =>
        client.Request("setFunctionBreakpoints", new JsonObject
        {
            ["breakpoints"] = new JsonArray(new JsonObject { ["name"] = InitializeVolumes })
        });

    // The arguments of a request that takes one.
    private static JsonObject Of(string name, JsonNode value) => new() { [name] = value };

    private static JsonObject First(JsonObject body, string list) =>
        (body[list] as JsonArray)?[0] as JsonObject ?? throw new AssertFailedException($"No {list}.");

    private static string Modules =>
        Path.Join(Apple3SdkModules.Directory(SosBootDiskTests.SdkDirectory), "BusinessBasic", "Modules");

    // A SOS disk image that boots a version of BASIC, which runs the program as HELLO, with three modules.
    private static byte[] Disk(int version, params string[] program)
    {
        string interpreter = Path.Join(Modules, "..", "BusinessBasic.asm");
        AssemblyResult basic = version switch
        {
            110 => Apple3SdkModules.AssembleBusinessBasic11(interpreter),
            120 => Apple3SdkModules.AssembleBusinessBasic12(interpreter),
            130 => Apple3SdkModules.AssembleBusinessBasic13(interpreter),
            _ => Apple3SdkModules.AssembleBusinessBasic(interpreter)
        };

        SosInterpreterFile code = SosInterpreterFile.Read(basic.Sections[0].Bytes.ToArray());
        SosVolumeBuilder disk = Apple3SdkModules.BuildSosBootDisk(
            SosBootDiskTests.SdkDirectory,
            "BASIC",
            code.LoadAddress,
            code.Code);

        string[] sources = ["ReadCrt", "TimeSet", "Volumes"];
        foreach (string source in sources)
        {
            string name = $"{source.ToUpperInvariant()}.INV";
            disk.Add(name, CodeFileType, 0, BusinessBasicModule.Build(Path.Join(Modules, $"{source}.asm")));
        }

        BasicProgram hello = BasicProgram.Parse(string.Join('\n', program), BasicDialect.BusinessBasic).Program
            ?? throw new AssertFailedException("The program has an error.");

        // The file starts with two bytes that only 1.1 and 1.2 read: the length of the rest.
        byte[] file = hello.ToImage();
        file[0] = (byte)(file.Length - 2);
        file[1] = (byte)((file.Length - 2) >> 8);
        disk.Add("HELLO", BasicProgramType, 0, file);
        return disk.Build(proDosOrder: false);
    }
}
