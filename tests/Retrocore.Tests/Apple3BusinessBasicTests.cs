// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Basic;
using Retrocore.Hosting;
using Retrocore.Machines.Apple3;
using Retrocore.Media;

namespace Retrocore.Tests;

/// <summary>
///  Verifies the debugger's support of Business BASIC's versions, 1.23, 1.0, 1.1, 1.2 and 1.3, each booted from a SOS
///  disk built from the SDK's sources.
/// </summary>
/// <remarks>
///  <para>
///   The boot ROM is the dump (<c>RETROCORE_APPLE3_ROMS</c>) or the SDK's build; the tests need nothing outside the
///   repository.
///  </para>
/// </remarks>
[TestClass]
public sealed class Apple3BusinessBasicTests
{
    // Where the interpreter's code can be.
    private const uint FirstAddress = 0x5000;
    private const uint KernelStart = 0xB800;

    // The register that says which bank $2000-$9FFF shows.
    private const ushort BankRegister = 0xFFEF;

    /// <summary>
    ///  With each version in memory, the debugger finds its hooks and its source, not another's, stops at an error
    ///  with its message, and reads the program, its variables, and its GOSUB and FOR entries.
    /// </summary>
    /// <param name="version">The version, as its source's <c>VERSION</c> has it.</param>
    /// <param name="signOn">How its sign-on starts.</param>
    [TestMethod]
    [DataRow(123, "Apple Business BASIC v1.23 ")]
    [DataRow(100, "APPLE BUSINESS BASIC V 1.0 ")]
    [DataRow(110, "Apple Business BASIC v1.1 ")]
    [DataRow(120, "Apple Business BASIC v1.2 ")]
    [DataRow(130, "Apple Business BASIC v1.3 ")]
    public void DebuggerFindsTheVersionInMemory(int version, string signOn)
    {
        string sdk = SosBootDiskTests.SdkDirectory;
        string source = Path.Join(Apple3SdkModules.Directory(sdk), "BusinessBasic", "BusinessBasic.asm");
        (SosVolumeBuilder disk, AssemblyResult interpreter) = BootDisk(version);

        Apple3Machine machine = Apple3MachineTests.Machine();
        Apple3DebugTarget target = new(machine);
        machine.Drives[0].Insert(SectorDiskConverter.Convert(disk.Build(proDosOrder: false), proDosOrder: false), "sdk", "DSK");
        DebugInfo debug = new();
        target.AddSdkModules(debug, sdk);
        target.HasBasicSource.Should().BeTrue();
        target.Basic.Should().BeNull("SOS has not loaded BASIC yet");

        // BASIC signs on, finds no HELLO, and prompts.
        bool SignsOn(string row) => row.Contains(signOn, StringComparison.Ordinal);
        bool Prompts()
        {
            string[] rows = machine.ReadTextScreen();
            return rows.Any(SignsOn) && rows.Any(row => row.StartsWith(')'));
        }

        MediaRun.Until(target, Prompts, 90 * (ulong)target.ClockHertz, "BASIC's prompt");

        // Its hooks are its source's, which the names resolve to.
        ushort gone = (ushort)interpreter.SymbolsWithHistoricalNames["GONE"];
        target.Basic.Should().BeSameAs(BasicDialect.BusinessBasic);
        BasicRom rom = target.BasicRom ?? throw new AssertFailedException("No Business BASIC in memory.");
        rom.Gone.Should().Be(gone);

        // Names several versions define change to this one's once it is found in memory; 1.23's are first already.
        target.AddLoadedModules(debug);
        target.AddLoadedModules(debug).Should().BeFalse("the version in memory is first now");

        // Another bank in the window, such as a driver's, is not BASIC's source, though its bytes happen to be the same.
        DebugPosition statement = debug.Position(target, gone) ?? throw new AssertFailedException("No source.");
        byte[] same = [.. Enumerable.Range(gone, statement.Size).Select(address => target.Peek((uint)address))];
        byte bank = machine.Bus.BankRegister;
        machine.Bus.Write(BankRegister, (byte)(bank - 1));
        for (int index = 0; index < same.Length; index++) { machine.Bus.Write((ushort)(gone + index), same[index]); }
        debug.Position(target, gone).Should().BeNull();
        target.Basic.Should().BeSameAs(BasicDialect.BusinessBasic, "BASIC is still in its bank");

        // Its names are its own all the same, a variable's too, whose byte is no longer the source's.
        debug.Resolve("ExecuteStatement", target).Should().Be(gone);
        debug.Resolve("BasicBank", target).Should().Be(interpreter.SymbolsWithHistoricalNames["BASICBNK"]);
        machine.Bus.Write(BankRegister, bank);
        debug.Position(target, gone).Should().Be(statement);

        foreach (char key in "10 GOSUB 20\r20 FOR A=42 TO 43:GOSUB 30\r30 GOTO 999\rRUN\r")
        {
            target.Key(key).Should().BeTrue();
        }

        RunTo(rom.Gone);
        debug.Resolve("ExecuteStatement", target).Should().Be(gone);

        // Where memory shows Business BASIC's source, it is this version's, though a few of another's bytes match.
        DebugInfo own = new();
        own.Add(new SourceMapModule(interpreter, area: null));
        string? folder = Path.GetDirectoryName(Path.GetFullPath(source));
        int found = 0;
        for (uint address = FirstAddress; address < KernelStart; address++)
        {
            if (debug.Position(target, address) is not { } position) { continue; }
            SourceLine line = position.Chain[0];
            if (Path.GetDirectoryName(line.Path) != folder) { continue; }
            SourceLine? expected = own.Position(target, address)?.Chain[0];
            line.Should().Be(expected, $"${address:X4} is this version's");
            debug.Modules.Count(module => module.DocumentsAt(target, address) && InBasic(module)).Should().Be(1);
            found++;
        }

        found.Should().BeGreaterThan(20_000);
        target.InRom(gone).Should().BeTrue();

        RunTo(rom.Error);
        Apple3BasicMemory memory = new(machine.Bus);
        target.BasicError().Message.Should().Be("?UNDEF'D STATEMENT ERROR");
        BasicProgram.Read(BasicDialect.BusinessBasic, memory).ToText().Should().Be("10 GOSUB 20\n20 FOR A=42 TO 43:GOSUB 30\n30 GOTO 999\n");
        BasicVariables variables = new(BasicDialect.BusinessBasic, memory);
        BasicVariable a = variables.Simple().Single();
        a.Name.Should().Be("A");
        variables.Read(a.Kind, a.ValueAddress).Number.Should().Be(42);

        // The stack has both GOSUBs, the newest first, and the FOR between them.
        target.BasicGosubs.Should().NotBeNull();
        target.BasicGosubs.Select(entry => entry.Line).Should().Equal(20, 10);
        BasicLoop loop = variables.Loops(target.BasicStack, target.BasicForSize, target.BasicGosubSize).Single();
        loop.Limit.Should().Be(43);
        loop.Line.Should().Be(20);

        bool InBasic(IDebugModule module) => module.TryResolve("ExecuteStatement", out _);

        void RunTo(int address)
        {
            ulong deadline = target.CycleCount + (20 * (ulong)target.ClockHertz);
            while (!target.IsInstructionBoundary || target.ProgramCounter != address)
            {
                if (target.CycleCount >= deadline) { Assert.Fail($"${address:X4} was not reached."); }
                target.StepCycle();
            }
        }
    }

    /// <summary>
    ///  Starts a SOS disk that boots a version of Business BASIC, all from the SDK's sources: on SOS 1.3, or SOS 1.0 for
    ///  BASIC 1.0, whose code reaches past where the later kernels start.
    /// </summary>
    /// <param name="version">BASIC's version, as its source's <c>VERSION</c> has it.</param>
    /// <returns>The disk, and BASIC's interpreter.</returns>
    internal static (SosVolumeBuilder Disk, AssemblyResult Interpreter) BootDisk(int version)
    {
        string sdk = SosBootDiskTests.SdkDirectory;
        string roms = Apple3SdkModules.Directory(sdk);
        string source = Path.Join(roms, "BusinessBasic", "BusinessBasic.asm");
        AssemblyResult interpreter = version switch
        {
            100 => Apple3SdkModules.AssembleBusinessBasic10(source),
            110 => Apple3SdkModules.AssembleBusinessBasic11(source),
            120 => Apple3SdkModules.AssembleBusinessBasic12(source),
            130 => Apple3SdkModules.AssembleBusinessBasic13(source),
            _ => Apple3SdkModules.AssembleBusinessBasic(source)
        };

        byte[] file = interpreter.Sections[0].Bytes.ToArray();
        if (version == 100)
        {
            string path = Path.Join(roms, "Sos", "SosKernel.asm");
            byte[] kernel = Apple3SdkModules.AssembleSosKernel(path, version: 100).Sections[0].Bytes.ToArray();
            byte[] drivers = Apple3SdkModules.BuildSosDriverFile(sdk, drives: 1, ["Console"]);
            return (SosBootDisk.Create("BASIC", Apple3SdkModules.BuildSosBoot(sdk), kernel, drivers, file), interpreter);
        }

        SosInterpreterFile code = SosInterpreterFile.Read(file);
        return (Apple3SdkModules.BuildSosBootDisk(sdk, "BASIC", code.LoadAddress, code.Code), interpreter);
    }
}
