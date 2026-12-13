// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Basic;
using Retrocore.Hosting;
using Retrocore.Machines.Kaypro;
using Retrocore.Machines.Trs80;

namespace Retrocore.Tests;

/// <summary>
///  Where Set Next Statement puts SAVTXT, against where Level II's own NEWSTT puts it.
/// </summary>
[TestClass]
public sealed class MicrosoftSavedTextTests
{
    /// <summary>
    ///  Level II's target moves SAVTXT, at the ROM's own address, to the zero before a line for its first statement
    ///  and to the colon for a later one.
    /// </summary>
    /// <param name="revision">The Level II revision, assembled from the SDK's source.</param>
    [TestMethod]
    [DataRow(12)]
    [DataRow(13)]
    public void Level2SetsSavtxt(int revision)
    {
        AssemblyResult rom = BasicMachines.Level2(revision);
        Trs80Machine machine = BasicMachines.BootLevel2(rom);
        BasicMachines.Type(machine, "10 A=1\r");
        BasicMachines.Type(machine, "20 B=2:C=3\r");
        while (!machine.Processor.IsInstructionBoundary) { machine.StepCycle(); }
        Trs80DebugTarget target = new(machine, revision);
        int Word(int address) => machine.Bus.Peek((ushort)address) | (machine.Bus.Peek((ushort)(address + 1)) << 8);
        Check(target.SetBasicStatement, Word, (int)rom.Symbol("TXTTAB"), (int)rom.Symbol("SAVTXT"));
    }

    /// <summary>
    ///  MBASIC's target moves SAVTXT as Level II's does; inconclusive without the Kaypro disks.
    /// </summary>
    [TestMethod]
    public void MbasicSetsSavtxt()
    {
        KayproMachine machine = MbasicOracleTests.StartMbasic();
        MbasicOracleTests.Command(machine, "10 A=1");
        MbasicOracleTests.Command(machine, "20 B=2:C=3");
        while (!machine.Processor.IsInstructionBoundary) { machine.StepCycle(); }
        KayproDebugTarget target = new(machine);
        int Word(int address) => machine.Bus.PeekRam((ushort)address) | (machine.Bus.PeekRam((ushort)(address + 1)) << 8);
        Check(target.SetBasicStatement, Word, MbasicMemory.TXTTAB, MbasicMemory.SAVTXT);
    }

    /// <summary>
    ///  At each statement GONE runs, SAVTXT is what the debugger would set for that text pointer: the colon before a
    ///  later statement, and for a line's first, the last line's included, the zero before the line.
    /// </summary>
    /// <param name="revision">The Level II revision, assembled from the SDK's source.</param>
    [TestMethod]
    [DataRow(12)]
    [DataRow(13)]
    public void SavedTextIsWhereNewsttPutsIt(int revision)
    {
        AssemblyResult rom = BasicMachines.Level2(revision);
        Trs80Machine machine = BasicMachines.BootLevel2(rom);
        foreach (string line in (string[])["10 A=1", "20 B=2:C=3", "300 D=4:E=5", "15000 F=6"])
        {
            BasicMachines.Type(machine, line + "\r");
        }

        ushort gone = (ushort)rom.Symbol("GONE");
        int currentLine = (int)rom.Symbol("CURLIN");
        int textStart = (int)rom.Symbol("TXTTAB");
        int savedText = (int)rom.Symbol("SAVTXT");
        int Word(int address) => machine.Bus.Peek((ushort)address) | (machine.Bus.Peek((ushort)(address + 1)) << 8);
        foreach (char character in "RUN\r") { machine.Bus.Keyboard.Type((byte)character); }

        List<(int Line, int Saved, int Expected)> seen = [];
        for (int count = 0; count < 20_000_000 && seen.Count < 6; count++)
        {
            machine.StepInstruction(64);
            if (machine.Processor.Registers.PC != gone || Word(currentLine) is 0xFFFF) { continue; }
            int pointer = machine.Processor.Registers.HL;
            seen.Add((Word(currentLine), Word(savedText), MicrosoftSavedText.For(Word, Word(textStart), pointer)));
        }

        seen.Select(statement => statement.Line).Should().Equal(10, 20, 20, 300, 300, 15000);
        foreach ((int line, int saved, int expected) in seen)
        {
            expected.Should().Be(saved, $"NEWSTT left SAVTXT so in line {line}");
        }
    }

    // Sets line 20's first statement and then its second, as the session passes them (the byte before each), and
    // checks SAVTXT after each: the zero ending line 10, then the colon.
    private static void Check(Action<int, int> set, Func<int, int> word, int textStart, int savedText)
    {
        int line20 = word(word(textStart));
        word(line20 + 2).Should().Be(20);
        set(20, line20 + 3);
        word(savedText).Should().Be(line20 - 1, "NEWSTT leaves SAVTXT on the zero ending line 10");
        int colon = line20 + 4;
        while ((word(colon) & 0xFF) != ':') { colon++; }
        set(20, colon);
        word(savedText).Should().Be(colon, "NEWSTT leaves SAVTXT on the colon");
    }
}
