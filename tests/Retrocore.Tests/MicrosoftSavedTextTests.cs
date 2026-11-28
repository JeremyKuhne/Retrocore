// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Debug;
using Retrocore.Machines.Trs80;

namespace Retrocore.Tests;

/// <summary>
///  Where Set Next Statement puts SAVTXT, against where Level II's own NEWSTT puts it.
/// </summary>
[TestClass]
public sealed class MicrosoftSavedTextTests
{
    private const int CurrentLine = 0x40A2;
    private const int TextStart = 0x40A4;
    private const int SavedText = 0x40E6;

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
        int Word(int address) => machine.Bus.Peek((ushort)address) | (machine.Bus.Peek((ushort)(address + 1)) << 8);
        foreach (char character in "RUN\r") { machine.Bus.Keyboard.Type((byte)character); }

        List<(int Line, int Saved, int Expected)> seen = [];
        for (int count = 0; count < 20_000_000 && seen.Count < 6; count++)
        {
            machine.StepInstruction(64);
            if (machine.Processor.Registers.PC != gone || Word(CurrentLine) is 0xFFFF) { continue; }
            int pointer = machine.Processor.Registers.HL;
            seen.Add((Word(CurrentLine), Word(SavedText), MicrosoftSavedText.For(Word, Word(TextStart), pointer)));
        }

        seen.Select(statement => statement.Line).Should().Equal(10, 20, 20, 300, 300, 15000);
        foreach ((int line, int saved, int expected) in seen)
        {
            expected.Should().Be(saved, $"NEWSTT left SAVTXT so in line {line}");
        }
    }
}
