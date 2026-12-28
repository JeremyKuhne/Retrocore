// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using Retrocore.Assembler;
using Retrocore.Cpu.Z80;
using Retrocore.Machines;
using Retrocore.Machines.Apple3;
using Retrocore.Media;
using Retrocore.Media.Floppy;

namespace Retrocore.Tests;

/// <summary>
///  Microsoft's SoftCard /// on the Apple III: its mapping PROM's source, its switch and registers, and CP/M from its
///  master disk.
/// </summary>
/// <remarks>
///  <para>
///   The CP/M test needs the disk in <c>RETROCORE_SOFTCARD3</c> or <c>softcard3</c> (<see cref="TestMedia"/>), and is
///   inconclusive without it; the Apple III's ROM is the dump or the SDK's build. The PROM's test needs MAME's
///   <c>softcard3.rom</c> in the variable's <c>extract</c>, or <c>softcard3/extract</c> in the external files.
///  </para>
/// </remarks>
[TestClass]
public sealed class SoftCard3Tests
{
    private const string Master = "Apple Softcard III CPM Master Diskette (076-0002) Apple 1982.dsk";

    private static string Fixture(string name) => TestMedia.PathIn("RETROCORE_SOFTCARD3", "softcard3", name);

    /// <summary>
    ///  The PROM's source assembles to the PROM.
    /// </summary>
    [TestMethod]
    public void PromSourceIsByteIdentical()
    {
        string dump = ExternalTestData.RomPath("RETROCORE_SOFTCARD3", "softcard3", Path.Join("extract", "softcard3.rom"));
        if (!File.Exists(dump)) { Assert.Inconclusive($"No PROM dump at {dump}."); }
        Prom().Should().Equal(File.ReadAllBytes(dump));
    }

    /// <summary>
    ///  The PROM puts Z80 page 0 at Apple $2000, the I/O page at Z80 $A000 and zero page at Z80 $F000.
    /// </summary>
    [TestMethod]
    public void PromMapsTheZ80()
    {
        SoftCard3 card = Machine().Bus.InstallSoftCard(slot: 4, Prom());
        card.Translate(0x0000).Should().Be(0x2000);
        card.Translate(0xA010).Should().Be(0xC010);
        card.Translate(0xE4FC).Should().Be(0xFFFC);
        card.Translate(0xF0FF).Should().Be(0x00FF);
    }

    /// <summary>
    ///  The card's I/O reads $50; after $01 and $10 are written there, a read of $FFFC starts the Z80 from zero, which
    ///  runs until <c>OUT ($00),A</c> gives the bus back, and the 6502 goes on after its read.
    /// </summary>
    [TestMethod]
    public void SwitchesToTheZ80AndBack()
    {
        Apple3Machine machine = SwitchingMachine(out SoftCard3 card);
        machine.Run(2_000);
        card.OwnsBus.Should().BeFalse();
        card.TimerRunning.Should().BeFalse();
        machine.Bus.Peek(0x0010).Should().Be(0x50);
        machine.Bus.Peek(0x2100).Should().Be(0x5A);
        machine.Processor.Registers.ProgramCounter.Should().BeInRange(0xA015, 0xA017);
        card.Processor.Registers.PC.Should().Be(0x0007);
        card.WaitingAtInstruction.Should().BeTrue("WAIT holds the HALT's opcode fetch, before its read");
    }

    // A machine whose 6502 switches to a Z80 program that stores $5A and gives the bus back.
    private static Apple3Machine SwitchingMachine(out SoftCard3 card)
    {
        Apple3Machine machine = Machine();
        card = machine.Bus.InstallSoftCard(slot: 4, Prom());

        // The Z80 stores $5A at Z80 $0100 (Apple $2100) and gives the bus back: LD A,$5A; LD ($0100),A; OUT ($00),A.
        ReadOnlySpan<byte> z80 = [0x3E, 0x5A, 0x32, 0x00, 0x01, 0xD3, 0x00, 0x76];
        // The 6502, from $A000, at 1 MHz with I/O on: arm the card in slot 4 ($C0C0), switch, then loop.
        ReadOnlySpan<byte> host =
        [
            0xA9, 0x01, 0x8D, 0xC0, 0xC0,       // LDA #$01; STA $C0C0
            0xA9, 0x10, 0x8D, 0xC0, 0xC0,       // LDA #$10; STA $C0C0
            0xAD, 0xC0, 0xC0, 0x85, 0x10,       // LDA $C0C0; STA $10
            0xAD, 0xFC, 0xFF,                   // LDA $FFFC
            0xAD, 0xFD, 0xFF,                   // LDA $FFFD
            0x4C, 0x15, 0xA0                    // JMP *
        ];

        Start(machine, host);
        for (int i = 0; i < z80.Length; i++) { machine.Bus.DmaWrite((ushort)(0x2000 + i), z80[i]); }
        return machine;
    }

    /// <summary>
    ///  Stepping by Z80 T-states runs the machine as stepping by cycles does: at 1 MHz a cycle holds two T-states,
    ///  sometimes three, and a cycle is done only after its last.
    /// </summary>
    [TestMethod]
    public void TStatesStepAsCyclesDo()
    {
        Apple3Machine byCycle = SwitchingMachine(out SoftCard3 cycleCard);
        Apple3Machine byTState = SwitchingMachine(out SoftCard3 tStateCard);
        byCycle.Run(2_000);

        int steps = 0;
        int mostInCycle = 0;
        int inCycle = 0;
        while (byTState.Cycles < byCycle.Cycles || byTState.MidCycle)
        {
            byTState.StepTState();
            steps++;
            inCycle++;
            if (!byTState.MidCycle)
            {
                mostInCycle = Math.Max(mostInCycle, inCycle);
                inCycle = 0;
            }
        }

        steps.Should().BeGreaterThan(2_000, "the Z80's cycles take two or three steps each");
        mostInCycle.Should().BeInRange(2, 3);
        byTState.Time.Should().Be(byCycle.Time);
        byTState.Processor.Registers.Should().Be(byCycle.Processor.Registers);
        tStateCard.Processor.Registers.Should().Be(cycleCard.Processor.Registers);
        tStateCard.OwnsBus.Should().Be(cycleCard.OwnsBus);
        byTState.Bus.Peek(0x2100).Should().Be(0x5A);
    }

    /// <summary>
    ///  An NMI raised while stopped mid-cycle, after the 6502 has run its part of the cycle beside the Z80 finishing
    ///  its last instruction, is still raised when the cycle finishes, for the 6502's next cycle, rather than being
    ///  cleared with this one.
    /// </summary>
    [TestMethod]
    public void NmiRaisedMidCycleWaitsForTheNextCycle()
    {
        Apple3Machine machine = SwitchingMachine(out SoftCard3 card);
        while (!(card.Running && !card.OwnsBus && machine.MidCycle)) { machine.StepTState(); }
        machine.PressReset(control: false);
        while (machine.MidCycle) { machine.StepTState(); }
        (machine.Processor.Signals & ProcessorSignals.NonMaskableInterrupt).Should().NotBe(ProcessorSignals.None);
    }

    /// <summary>
    ///  A reset while stopped mid-cycle finishes the cycle first, so the machine is where a reset between whole
    ///  cycles leaves it, and the next cycle starts afresh.
    /// </summary>
    [TestMethod]
    public void ResetMidCycleFinishesTheCycle()
    {
        Apple3Machine byCycle = SwitchingMachine(out SoftCard3 cycleCard);
        Apple3Machine byTState = SwitchingMachine(out SoftCard3 tStateCard);
        while (!(tStateCard.OwnsBus && byTState.MidCycle)) { byTState.StepTState(); }
        byCycle.Run(byTState.Cycles + 1 - byCycle.Cycles);

        byTState.Reset();
        byCycle.Reset();
        byTState.MidCycle.Should().BeFalse();
        byTState.Cycles.Should().Be(byCycle.Cycles);
        byTState.Time.Should().Be(byCycle.Time);
        tStateCard.Processor.Registers.Should().Be(cycleCard.Processor.Registers);

        byTState.Run(1_000);
        byCycle.Run(1_000);
        byTState.Processor.Registers.Should().Be(byCycle.Processor.Registers);
        tStateCard.Processor.Registers.Should().Be(cycleCard.Processor.Registers);
    }

    /// <summary>
    ///  A card taken out mid-cycle runs no more of the cycle's T-states, and the cycle finishes.
    /// </summary>
    [TestMethod]
    public void CardTakenOutMidCycleStops()
    {
        Apple3Machine machine = SwitchingMachine(out SoftCard3 card);
        while (!(card.OwnsBus && machine.MidCycle)) { machine.StepTState(); }
        Z80Registers before = card.Processor.Registers;
        machine.Bus.RemoveCard(card.Slot);
        machine.StepTState();
        machine.MidCycle.Should().BeFalse();
        card.Processor.Registers.Should().Be(before);
        machine.Run(100);
    }

    /// <summary>
    ///  Without $10 written, a read of $FFFC reads the ROM and does not switch. With it written, a peek there sees
    ///  the card's $FF without switching.
    /// </summary>
    [TestMethod]
    public void FffcSwitchesOnlyWhenEnabled()
    {
        Apple3Machine machine = Machine();
        SoftCard3 card = machine.Bus.InstallSoftCard(slot: 4, Prom());
        Start(machine, [0xAD, 0xFC, 0xFF, 0x85, 0x10, 0x4C, 0x05, 0xA0]);
        machine.Run(100);
        card.Running.Should().BeFalse();
        machine.Bus.Peek(0x0010).Should().Be(machine.Bus.Rom[0xFFC]);

        machine.Bus.Write(0xC0C0, 0x10);
        machine.Bus.Peek(0xFFFC).Should().Be(0xFF);
        card.Running.Should().BeFalse();
    }

    /// <summary>
    ///  A Z80 that never gives the bus back loses it when the supervision timer runs out.
    /// </summary>
    [TestMethod]
    public void TimerGivesTheBusBack()
    {
        Apple3Machine machine = Machine();
        SoftCard3 card = machine.Bus.InstallSoftCard(slot: 4, Prom());
        Start(machine, [0xA9, 0x10, 0x8D, 0xC0, 0xC0, 0xAD, 0xFC, 0xFF, 0x4C, 0x08, 0xA0]);
        machine.Bus.DmaWrite(0x2000, 0x18);     // JR *
        machine.Bus.DmaWrite(0x2001, 0xFE);
        machine.Run(1_000);
        card.OwnsBus.Should().BeTrue();
        machine.LastCycle.IsStalled.Should().BeTrue("the 6502 is held");
        machine.StepInstruction(maximumCycles: 8).Cycles.Should().Be(8, "the machine's cycles go on");
        machine.RunFor(TimeSpan.FromMilliseconds(250));
        card.OwnsBus.Should().BeFalse();
        machine.Processor.Registers.ProgramCounter.Should().BeInRange(0xA008, 0xA00A, "the 6502 loops on its JMP");
    }

    /// <summary>
    ///  CP/M boots from its master disk with the card in slot 4, to <c>A&gt;</c>, and DIR lists the disk.
    /// </summary>
    [TestMethod]
    public void CpmBootsAndListsTheDisk()
    {
        Apple3Machine machine = Booted(MasterImage());
        Screen(machine).Should().Contain("Apple SoftCard /// CP/M").And.Contain("56K Version 2.20");
        foreach (char key in "DIR\r") { machine.Bus.QueueKey((byte)key); }
        RunUntil(machine, "DDT      COM", seconds: 10);
    }

    /// <summary>
    ///  A file's blocks 128 to 139 are the disk's first three tracks, where <see cref="CpmVolume"/> reads them: CP/M
    ///  dumps a file whose one block is 139 from the end of track 2.
    /// </summary>
    [TestMethod]
    public void CpmReadsTheLastBlocksFromTheReservedTracks()
    {
        byte[] image = MasterImage();
        CpmVolume volume = CpmVolume.Read(image);
        volume.List()[0].Should().Be(new MediaFile("cp/m.sys", "31:cp/m.sys", "sys", 12 * 1024, Sectors: 12));
        byte[] records = CpmSectorOrder.SoftCard(image);
        volume.Read("31:cp/m.sys").Should().Equal(records[..(12 * 1024)]);

        CpmDisk.Add(records, CpmGeometry.SoftCard, "LAST", "TXT", [1]);
        byte[] last = [0, .. "LAST    TXT"u8];
        int entry = Enumerable.Range(0, 48).Select(index => CpmGeometry.SoftCard.BlockOffset(0) + (index * 32))
            .Single(offset => records.AsSpan(offset, last.Length).SequenceEqual(last));

        records[entry + 16] = 139;
        CpmSectorOrder.SoftCard(image, records);
        byte[] contents = CpmVolume.Read(image).Read("LAST.TXT");
        contents.Should().Equal(records[(11 * 1024)..((11 * 1024) + 128)]);
        contents.Distinct().Should().HaveCountGreaterThan(16, "the block has the system's code, which says where it is from");

        Apple3Machine machine = Booted(image);
        foreach (char key in "DUMP LAST.TXT\r") { machine.Bus.QueueKey((byte)key); }
        RunUntil(machine, "0070", seconds: 10);
        Screen(machine).Should().Contain($"0000 {string.Join(' ', contents[..8].Select(value => value.ToString("X2", CultureInfo.InvariantCulture)))}");
    }

    private static byte[] MasterImage()
    {
        string path = Fixture(Master);
        if (!File.Exists(path)) { Assert.Inconclusive($"Set RETROCORE_SOFTCARD3 to a folder with {Master}."); }
        return File.ReadAllBytes(path);
    }

    // A machine with the card in slot 4, CP/M booted from an image to A>.
    private static Apple3Machine Booted(byte[] image)
    {
        Apple3Machine machine = Machine();
        machine.Bus.InstallSoftCard(slot: 4, Prom());
        WozDisk media = SectorDiskConverter.Convert(image, proDosOrder: false);
        machine.Drives[0].Insert(media.Writable(), Master, "DSK");
        RunUntil(machine, "A>", seconds: 60);
        return machine;
    }

    /// <summary>
    ///  Assembles the mapping PROM from the SDK's source.
    /// </summary>
    /// <returns>The PROM's 256 bytes.</returns>
    internal static byte[] Prom()
    {
        string path = Path.GetFullPath(Path.Join(AppContext.BaseDirectory, "Inputs", "Apple3", "SoftCard3Prom.asm"));
        AssemblyResult result = new Assembler.Assembler().Assemble(
            new AssemblySource(File.ReadAllText(path), path),
            new AssemblyOptions("Z80", 0, 0x100) { SourceResolver = new FileAssemblySourceResolver() });

        result.Success.Should().BeTrue(string.Join(", ", result.Diagnostics.Select(diagnostic => diagnostic.Message)));
        return result.Sections[0].Bytes.ToArray();
    }

    private static Apple3Machine Machine() => Apple3MachineTests.Machine();

    // Runs a 6502 program from $A000 in the system bank. At power-on the environment register reads all ones: 1 MHz,
    // with I/O and the ROM on.
    private static void Start(Apple3Machine machine, ReadOnlySpan<byte> program)
    {
        for (int i = 0; i < program.Length; i++) { machine.Bus.Write((ushort)(0xA000 + i), program[i]); }
        while (!machine.Processor.IsInstructionBoundary) { machine.StepCycle(); }
        machine.Processor.Registers = machine.Processor.Registers with { ProgramCounter = 0xA000 };
    }

    private static string Screen(Apple3Machine machine) => string.Join('\n', machine.ReadTextScreen());

    private static void RunUntil(Apple3Machine machine, string text, int seconds)
    {
        for (int tenth = 0; tenth < seconds * 10; tenth++)
        {
            if (Screen(machine).Contains(text, StringComparison.Ordinal)) { return; }
            machine.RunFor(TimeSpan.FromSeconds(0.1));
        }

        Assert.Fail($"No \"{text}\" after {seconds} seconds. The screen:\n{Screen(machine)}");
    }
}
