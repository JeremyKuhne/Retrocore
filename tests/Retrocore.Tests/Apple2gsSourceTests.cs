// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.W65C816;
using Retrocore.Debug;
using Retrocore.Debug.Language;
using Retrocore.Documentation;
using Retrocore.Hosting;
using Retrocore.Machines.Apple2gs;
using System.Security.Cryptography;

namespace Retrocore.Tests;

/// <summary>
///  Verifies the SDK's native source of the Apple IIgs's Monitor, for each ROM. <see cref="AppleSoftTests"/> has its
///  AppleSoft.
/// </summary>
[TestClass]
public sealed class Apple2gsSourceTests
{
    private static readonly string s_inputs = Path.Join(AppContext.BaseDirectory, "Inputs");
    private static readonly string s_monitor = SdkModules.Apple2gsMonitorPath(s_inputs);

    /// <summary>
    ///  The source builds byte-identically to each ROM's Monitor, pinned by digest so no ROM is needed.
    /// </summary>
    /// <param name="version">The ROM.</param>
    /// <param name="expectedHash">The SHA-256 of $F800-$FFFF of the ROM's bank $FF.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00, "E31E71CCDF8172EDBFA0FF9E9C76AB1501E2B8D07F99D748EC124C654A36373D")]
    [DataRow(Apple2gsRomVersion.Rom01, "02422F97AF3B7513D001C7FB812179D1BA40083CA12B1737F1F61294AB202ED0")]
    [DataRow(Apple2gsRomVersion.Rom03, "7F6152E17034D6263F6423112DBC6A49192DCB31EB5E4293EC8029805CC145E6")]
    public void MonitorMatchesTheRom(Apple2gsRomVersion version, string expectedHash)
    {
        AssemblyResult result = SdkModules.AssembleApple2gsMonitor(s_monitor, version);

        result.Diagnostics.Should().BeEmpty();
        Convert.ToHexString(SHA256.HashData(result.Sections[0].Bytes.Span)).Should().Be(expectedHash);
    }

    /// <summary>
    ///  With the user's ROM dumps, the source also compares byte for byte, which names the first difference.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void MonitorMatchesTheDumps(Apple2gsRomVersion version)
    {
        ReadOnlySpan<byte> expected = Apple2gsRoms.LoadOrSkip(version).AsSpan()[^SdkModules.MonitorSize..];
        ReadOnlySpan<byte> actual = SdkModules.AssembleApple2gsMonitor(s_monitor, version).Sections[0].Bytes.Span;
        int first = actual.CommonPrefixLength(expected);
        first.Should().Be(SdkModules.MonitorSize, $"the first difference is at ${SdkModules.MonitorOrigin + first:X4}");
    }

    /// <summary>
    ///  The source refuses a <c>ROM_VERSION</c> that no digest checks.
    /// </summary>
    /// <param name="version">The value given for <c>ROM_VERSION</c>.</param>
    [TestMethod]
    [DataRow(2)]
    [DataRow(4)]
    public void UncheckedMonitorBuildIsRefused(int version)
    {
        string path = Path.GetFullPath(s_monitor);
        AssemblyOptions options = new(ProcessorVariant.Mos6502, SdkModules.MonitorOrigin, SdkModules.MonitorSize)
        {
            SourceResolver = new FileAssemblySourceResolver(),
            PredefinedSymbols = new Dictionary<string, long> { ["ROM_VERSION"] = version }
        };

        AssemblyResult result = new Assembler.Assembler().Assemble(new AssemblySource(File.ReadAllText(path), path), options);

        result.Success.Should().BeFalse();
        result.Diagnostics.Should().Contain(diagnostic =>
            diagnostic.Message.Contains("ROM_VERSION is 0, 1 or 3.", StringComparison.Ordinal));
    }

    /// <summary>
    ///  Each build's links reach what it assembles.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void MonitorLinksOnlyWhatItsBuildAssembles(Apple2gsRomVersion version)
    {
        AssemblyResult result = SdkModules.AssembleApple2gsMonitor(s_monitor, version);
        BuildLinkTests.AssertLinksAssembled(result, "Apple2gsMonitor", sdkBuild: version == Apple2gsRomVersion.Rom01);
    }

    /// <summary>
    ///  ROM 00's and ROM 03's builds pass the documentation lint, as <see cref="SdkDocumentationTests"/> checks that
    ///  ROM 01's, the source's default, does in the editor.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void MonitorDocumentationIsClean(Apple2gsRomVersion version)
    {
        AssemblyResult result = SdkModules.AssembleApple2gsMonitor(s_monitor, version);
        DocumentationResolver resolver = new(
            SdkDocumentationTests.Set(result, "Apple2gsMonitor"),
            SdkDocumentationTests.Sets(),
            isDirective: name => DirectiveDocs.Describe(name) is not null,
            isInstruction: InstructionDocs.IsMnemonic);

        string folder = Path.Join(Path.GetDirectoryName(Path.GetFullPath(s_monitor)), "Apple2gsMonitor");
        List<string> problems = [.. resolver.Lint()
            .Where(problem => problem.Path.StartsWith(folder, StringComparison.Ordinal))
            .Select(problem => $"{Path.GetFileName(problem.Path)}:{problem.Line + 1}: {problem.Text}")];

        problems.Should().BeEmpty($"the lint found:{Environment.NewLine}{string.Join(Environment.NewLine, problems)}");
    }

    /// <summary>
    ///  The Monitor debugs at its source in bank $00 and, where the firmware runs it, in bank $FF, only while the bank
    ///  shows the ROM; its names are bank $00's addresses. The ROM here is the SDK's own Monitor, so no dump is needed.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void MonitorDebugsInBothBanks(Apple2gsRomVersion version)
    {
        byte[] rom = new byte[(version == Apple2gsRomVersion.Rom03 ? 4 : 2) * Apple2gsBus.BankSize];
        SdkModules.AssembleApple2gsMonitor(s_monitor, version).Sections[0].Bytes.Span.CopyTo(rom.AsSpan()[^SdkModules.MonitorSize..]);
        using Apple2gsDebugTarget target = new(new Apple2gsMachine(version, rom), version);
        DebugInfo debug = new() { AddressMask = target.InstructionSet.AddressMask };
        target.AddSdkModules(debug, s_inputs);

        debug.Resolve("COUT", target).Should().Be(0xFDED);
        debug.Resolve("CharacterOut", target).Should().Be(0xFDED);
        debug.Resolve("GETNUM", target).Should().Be(0xFFA7);
        foreach (uint address in (ReadOnlySpan<uint>)[0x00_FDED, 0xFF_FDED])
        {
            SourceLine line = debug.Position(target, address)?.Chain[0] ?? throw new AssertFailedException($"No source at ${address:X6}.");
            Path.GetFileName(line.Path).Should().Be("Commands.asm");
            string[] lines = File.ReadAllLines(line.Path);
            lines[line.Line - 3].Should().Be(".proc CharacterOut");
            debug.Label(target, address).Should().Be("CharacterOut");
        }

        // RAM in bank $00's language card area is someone else's code; bank $FF is always the ROM.
        target.Machine.Bus.Read(0xC080, W65C816BusAccess.Data, out _);
        debug.Position(target, 0x00_FDED).Should().BeNull();
        debug.Position(target, 0xFF_FDED).Should().NotBeNull();
    }

    /// <summary>
    ///  With the user's ROMs, each routine whose comment says it keeps A, X or Y does, called as a program calls it, in
    ///  40 columns and in 80: much of the work is in the rest of the ROM, which has no source.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void MonitorKeepsTheRegistersItSays(Apple2gsRomVersion version)
    {
        const ushort Return = 0x0300;
        Apple2gsMachine machine = Apple2gsRoms.LoadMachineOrSkip(version);
        machine.RunUntil("startup device");
        AssemblyResult result = SdkModules.AssembleApple2gsMonitor(s_monitor, version);
        SourceMapModule module = new(result, Apple2gsMemoryArea.Rom);
        Dictionary<uint, DebugContract> contracts = DebugContracts.Build(
            new DocumentationResolver(module.Documentation),
            "Apple2gsMonitor",
            new DebugRegisters(W65C816Isa.Description),
            name => module.TryResolve(name, out long value) ? value : null);

        List<string> broken = [];
        int called = 0;
        foreach (string setUp in (ReadOnlySpan<string>)["InitDisplay", "TurnOn80"])
        {
            Call(setUp, (uint)result.Symbols[setUp]);
            foreach ((uint address, DebugContract contract) in contracts.OrderBy(entry => entry.Key))
            {
                string name = module.Label(address) ?? "";
                if (address < SdkModules.MonitorOrigin || contract.Registers.Count == 0) { continue; }

                // Two wait for a paddle's timer to run, and nothing starts it. RunCommand goes to a command's routine.
                if (name is "ReadPaddle::Waiting" or "WaitForPaddle" or "Commands::RunCommand") { continue; }
                if (name is "ReadKey" or "ReadKey::NoCursor" or "ReadKeyFromHook" or "KeyboardIn" or "ReadCharacter")
                {
                    machine.QueueKey((byte)'A');
                }

                called++;
                W65C816Registers after = Call(name, address);
                foreach (string register in contract.Registers)
                {
                    (int expected, int actual) = register switch
                    {
                        "A" => (5, after.Accumulator & 0xFF),
                        "X" => (2, after.X),
                        "Y" => (3, after.Y),
                        _ => (0, 0)
                    };

                    if (actual == expected) { continue; }
                    broken.Add($"{setUp}: {name} ${address:X4} {register} is ${actual:X2}, not ${expected:X2}");
                }
            }
        }

        string.Join('\n', broken).Should().BeEmpty();
        called.Should().BeGreaterThan(80);

        W65C816Registers Call(string name, uint address)
        {
            machine.Bus.Write(0x01FE, W65C816BusAccess.Data, unchecked((byte)(Return - 1)));
            machine.Bus.Write(0x01FF, W65C816BusAccess.Data, (Return - 1) >> 8);
            machine.Bus.Write(Return, W65C816BusAccess.Data, 0xEA);

            // These entries' callers have pushed a character or a status.
            bool pushed = name is "ScreenOutNoInverse::Pushed" or "RestoreRegisters::ExceptA";
            if (pushed) { machine.Bus.Write(0x01FD, W65C816BusAccess.Data, 0xB1); }
            while (!machine.Processor.IsInstructionBoundary) { machine.StepCycle(); }
            machine.Processor.Registers = new(
                Accumulator: 5,
                X: 2,
                Y: 3,
                StackPointer: (ushort)(pushed ? 0x01FC : 0x01FD),
                DirectPage: 0,
                DataBank: 0,
                ProgramBank: 0,
                (ushort)address,
                Status: 0x30,
                Emulation: true);

            for (int clock = 0; clock < 5_000_000; clock++)
            {
                machine.StepCycle();
                if (machine.Processor.IsInstructionBoundary
                    && machine.Processor.Registers is { ProgramBank: 0, ProgramCounter: Return } registers)
                {
                    return registers;
                }
            }

            broken.Add($"{name} did not return");
            return machine.Processor.Registers;
        }
    }
}
