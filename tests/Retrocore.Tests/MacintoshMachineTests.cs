// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Security.Cryptography;
using Retrocore.Cpu.M68000;
using Retrocore.Machines.Macintosh;

namespace Retrocore.Tests;

/// <summary>
///  The Macintosh 128K and 512K running programs: synthetic ones from the ROM and memory, and Apple's ROMs to their
///  request for a disk.
/// </summary>
[TestClass]
public class MacintoshMachineTests
{
    // The ROM's request for a disk, without and with the question mark that blinks on it, as MAME's mac128k has them in
    // memory: the SHA-256 of the 21,888 bytes.
    private const string DiskWithoutMark = "4f53a1e011f1a84bae3b66029b6d8807cbe99ea3983389dfd1e3c34be8104ad8";

    private const string DiskWithMark = "6961738057d95f99d0b3fca86500bceae9cdad383a627c581f267e31a259af3c";

    /// <summary>
    ///  From reset a program takes its vectors from the ROM at 0, moves to <c>$400000</c>, turns the overlay off and
    ///  uses memory at 0.
    /// </summary>
    [TestMethod]
    public void ProgramTurnsTheOverlayOff()
    {
        MacintoshMachine machine = new(MacModel.Mac128K, MacBusTests.Rom("""
                    .cpu M68000
                    .org 0
                    .dbyt $0000, $8000
                    .dbyt $0040, Start
            Start:  MOVE.B #$10,[$EFE7FE].L      ; PA4 an output, 0
                    MOVE.B #$00,[$EFFFFE].L
                    MOVE.L #$12345678,[$1000].L
            Done:   BRA Done
            """));

        machine.StepInstruction().Stop.Should().Be(StepStop.ResetCompleted);
        machine.Clock.Should().Be(40, "the reset sequence's reads all end with a slot of the ROM's");
        for (int i = 0; i < 3; i++) { machine.StepInstruction().Stop.Should().Be(StepStop.InstructionRetired); }
        machine.Bus.IsOverlaid.Should().BeFalse();
        machine.Bus.Ram[0x1000..0x1004].ToArray().Should().Equal(0x12, 0x34, 0x56, 0x78);
    }

    /// <summary>
    ///  <c>NOP</c>s run without waits in the ROM, and in memory wait for the screen's and the sound's words: over a
    ///  frame, at one word every four clocks, they get every slot in the ROM, and in memory only those left.
    /// </summary>
    [TestMethod]
    public void MemoryRunsSlowerThanTheRom()
    {
        byte[] rom = new byte[MacModel.Mac128K.RomSize];
        for (int i = 0; i < rom.Length; i += 2) { (rom[i], rom[i + 1]) = (0x4E, 0x71); }

        // The reset vector's program counter must be even; the test then sets its own.
        rom[7] = 0x70;
        CountNops(new(MacModel.Mac128K, rom), 0x40_0008).Should().BeInRange(
            MacVideo.ClocksPerFrame / 4 - 1,
            MacVideo.ClocksPerFrame / 4 + 1);

        MacintoshMachine machine = new(MacModel.Mac128K, rom);
        rom.CopyTo(machine.Bus.Ram);
        rom.CopyTo(machine.Bus.Ram[rom.Length..]);
        int taken = MacVideo.LinesPerFrame + (32 * (MacVideo.LinesPerFrame - MacVideo.BlankLines));
        int free = (MacVideo.ClocksPerFrame / 4) - taken;
        CountNops(machine, 0x60_0008).Should().BeInRange(free - 1, free + 1);
    }

    /// <summary>
    ///  Vertical blanking interrupts a stopped 68000 through the level 1 autovector once a frame.
    /// </summary>
    [TestMethod]
    public void VerticalBlankingInterrupts()
    {
        MacintoshMachine machine = new(MacModel.Mac512K, MacBusTests.Rom("""
                    .cpu M68000
                    .org 0
                    .dbyt $0060, $8000
                    .dbyt $0040, Start
                    .org $64                     ; the level 1 autovector
                    .dbyt $0040, Blank
                    .org $100
            Start:  MOVEQ #0,D0
                    MOVE.B #$82,[$EFFDFE].L      ; the VIA's CA1 interrupt
            Wait:   STOP #$2000
                    BRA Wait
            Blank:  ADDQ.W #1,D0
                    MOVE.B #$02,[$EFFBFE].L
                    RTE
            """));

        machine.RunTo((10 * MacVideo.ClocksPerFrame) - 100);
        machine.Processor.Registers.D0.Should().Be(10);
        machine.Processor.IsStopped.Should().BeTrue();
    }

    /// <summary>
    ///  An interrupt less than two clocks before the end of an instruction's last bus cycle waits for the next
    ///  instruction, as the 68000 samples it there. The VIA's timer raises it as the VIA's cycle ends, every ten clocks,
    ///  among <c>NOP</c>s of four clocks.
    /// </summary>
    /// <param name="count">What the timer counts from, which moves the interrupt among the <c>NOP</c>s.</param>
    [TestMethod]
    [DataRow(0x40)]
    [DataRow(0x41)]
    [DataRow(0x42)]
    [DataRow(0x43)]
    public void ALateInterruptWaitsForAnInstruction(int count)
    {
        MacintoshMachine machine = new(MacModel.Mac512K, MacBusTests.Rom($"""
                    .cpu M68000
                    .org 0
                    .dbyt $0060, $8000
                    .dbyt $0040, Start
                    .org $64                     ; the level 1 autovector
                    .dbyt $0040, Done
                    .org $100
            Start:  MOVE.B #$C0,[$EFFDFE].L      ; the VIA's timer 1 interrupt
                    MOVE.B #{count},[$EFE9FE].L
                    MOVE.B #0,[$EFEBFE].L
                    ANDI #$F8FF,SR
                    .repeat 500
                    NOP
                    .endrepeat
            Done:   BRA Done
            """));

        for (int i = 0; i < 5; i++) { machine.StepInstruction(); }
        while (machine.Bus.InterruptLevel == 0)
        {
            machine.StepInstruction().Cycles.Should().Be(4, "a NOP in the ROM");
            machine.Bus.RunTo(machine.Clock);
        }

        ulong raised = machine.Clock - (machine.Clock % MacBus.ClocksPerViaCycle);
        if (machine.Clock - raised < 2) { machine.StepInstruction().Stop.Should().Be(StepStop.InstructionRetired); }
        machine.StepInstruction().Stop.Should().Be(StepStop.InterruptEntered);
    }

    /// <summary>
    ///  The vertical sync's interrupt is from its fall, at clock 9 of a frame, whatever clock the step ends at.
    /// </summary>
    /// <param name="end">The clock of the frame that the step ends at.</param>
    /// <param name="edge">The clock of the frame that the request is from.</param>
    [TestMethod]
    [DataRow(12, 9)]
    [DataRow(10, 9)]
    public void TheVerticalSyncInterruptsFromItsEdge(int end, int edge)
    {
        MacBus bus = new(MacModel.Mac512K, new byte[MacModel.Mac512K.RomSize]);
        bus.RunTo(100);
        bus.Via.Write(14, 0x82);
        bus.Via.Read(1);
        bus.RunTo((ulong)(MacVideo.ClocksPerFrame + end - 4));
        bus.InterruptLevel.Should().Be(0);
        bus.RunTo((ulong)(MacVideo.ClocksPerFrame + end));
        bus.InterruptLevel.Should().Be(1);
        bus.InterruptClock((ulong)(MacVideo.ClocksPerFrame + end - 4)).Should().Be((ulong)(MacVideo.ClocksPerFrame + edge));
    }

    /// <summary>
    ///  The <c>RESET</c> instruction resets the VIA, and its overlay output is an input again, so the ROM is at 0.
    /// </summary>
    [TestMethod]
    public void TheResetInstructionResetsTheBoard()
    {
        MacintoshMachine machine = new(MacModel.Mac128K, MacBusTests.Rom("""
                    .cpu M68000
                    .org 0
                    .dbyt $0000, $8000
                    .dbyt $0040, Start
            Start:  MOVE.B #$10,[$EFE7FE].L      ; PA4 an output, 0
                    MOVE.B #$00,[$EFFFFE].L
                    RESET
            Done:   BRA Done
            """));

        for (int i = 0; i < 3; i++) { machine.StepInstruction(); }
        machine.Bus.IsOverlaid.Should().BeFalse();
        machine.StepInstruction();
        machine.Bus.IsOverlaid.Should().BeTrue();
        machine.StepInstruction().Stop.Should().Be(StepStop.InstructionRetired, "the 68000 goes on");
    }

    /// <summary>
    ///  A double bus fault, from a stack pointer left odd, halts the 68000 while the board goes on, until the reset
    ///  switch.
    /// </summary>
    [TestMethod]
    public void DoubleFaultHaltsUntilReset()
    {
        MacintoshMachine machine = new(MacModel.Mac128K, MacBusTests.Rom("""
                    .cpu M68000
                    .org 0
                    .dbyt $0060, $8001
                    .dbyt $0040, Start
            Start:  TST.W [$1].L
            """));

        machine.RunTo(MacVideo.ClocksPerFrame);
        machine.Processor.IsHalted.Should().BeTrue();
        machine.Bus.Video.Frames.Should().Be(1);
        machine.StepInstruction().Stop.Should().Be(StepStop.Stopped);
        machine.PressReset();
        machine.StepInstruction().Should().Be(
            new ProcessorExecutionResult { Stop = StepStop.ResetCompleted, Cycles = 40 });
    }

    /// <summary>
    ///  The screen and the alternate one, at the top of memory, a set bit black, high bit leftmost; and what the beam
    ///  has shown is what memory held as it passed.
    /// </summary>
    [TestMethod]
    public void ScreenShowsMemory()
    {
        MacintoshMachine machine = new(MacModel.Mac512K, new byte[MacModel.Mac512K.RomSize]);
        MacVideo video = machine.Bus.Video;
        video.ScreenAddress.Should().Be(0x7_A700);
        video.SoundAddress.Should().Be(0x7_FD00);
        machine.Bus.Ram[0x7_A700] = 0x80;
        machine.Bus.Ram[0x7_A700 + 21887] = 0x01;
        machine.Bus.RunTo(MacVideo.ClocksPerFrame);
        machine.Bus.Ram[0x7_A700] = 0x40;

        byte[] pixels = new byte[video.Width * video.Height * 4];
        video.Render(pixels, scanned: true);
        BlackPixels(pixels).Should().Equal(0, (512 * 342) - 1);
        video.Render(pixels, scanned: false);
        BlackPixels(pixels).Should().Equal(1, (512 * 342) - 1);

        // The VIA's PA6 and PA3.
        machine.Bus.Write(0xEF_E7FE, new(M68000FunctionCode.SupervisorData, M68000DataStrobes.Upper), 0x4848);
        machine.Bus.Write(0xEF_FFFE, new(M68000FunctionCode.SupervisorData, M68000DataStrobes.Upper), 0);
        video.ScreenAddress.Should().Be(0x7_2700);
        video.SoundAddress.Should().Be(0x7_A100);
    }

    /// <summary>
    ///  Each line reads the word of the sound buffer of its own number, 370 a frame from the first blank line.
    /// </summary>
    [TestMethod]
    public void EachLineReadsItsSoundWord()
    {
        MacintoshMachine machine = new(MacModel.Mac128K, new byte[MacModel.Mac128K.RomSize]);
        for (int line = 0; line < MacVideo.LinesPerFrame; line++)
        {
            machine.Bus.Ram[0x1_FD00 + (2 * line)] = (byte)(line >> 8);
            machine.Bus.Ram[0x1_FD01 + (2 * line)] = (byte)line;
        }

        for (int line = 0; line < 2 * MacVideo.LinesPerFrame; line++)
        {
            machine.Bus.RunTo((ulong)(line * MacVideo.ClocksPerLine));
            machine.Bus.Video.SoundWord.Should().Be((ushort)(line % MacVideo.LinesPerFrame));
        }
    }

    /// <summary>
    ///  Apple's ROM tests the machine and asks for a disk, the question mark blinking, with the screens MAME's has.
    /// </summary>
    /// <param name="is512K">Whether it is the 512K, with its ROM.</param>
    /// <param name="seconds">Seconds to run, enough for its memory test.</param>
    [TestMethod]
    [TestCategory("Conformance")]
    [DataRow(false, 5)]
    [DataRow(true, 9)]
    public void RomAsksForADisk(bool is512K, int seconds)
    {
        MacintoshMachine machine = MacRoms.LoadMachine(is512K ? MacModel.Mac512K : MacModel.Mac128K);
        HashSet<string> screens = [];
        for (int quarter = 0; quarter < 8; quarter++)
        {
            machine.RunTo((((ulong)seconds * 4) + (ulong)quarter) * MacintoshMachine.ClocksPerSecond / 4);
            screens.Add(ScreenHash(machine));
        }

        machine.Processor.IsHalted.Should().BeFalse();
        screens.Should().Contain(DiskWithoutMark);
        screens.Should().Contain(DiskWithMark);
    }

    /// <summary>
    ///  Gets the SHA-256 of the screen's 21,888 bytes.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <returns>The hash, in lower case.</returns>
    internal static string ScreenHash(MacintoshMachine machine) => Convert.ToHexStringLower(
        SHA256.HashData(machine.Bus.Ram.Slice(machine.Bus.Video.ScreenAddress, 21888)));

    // The instructions run in a frame from an address, after the first two lines there.
    private static int CountNops(MacintoshMachine machine, uint address)
    {
        machine.StepInstruction();
        machine.Processor.Registers = machine.Processor.Registers with { ProgramCounter = address };
        machine.RunTo(2 * MacVideo.ClocksPerLine);
        ulong end = machine.Clock + MacVideo.ClocksPerFrame;
        int count = 0;
        while (machine.Clock < end)
        {
            machine.StepInstruction();
            count++;
        }

        return count;
    }

    private static List<int> BlackPixels(byte[] pixels)
    {
        List<int> black = [];
        for (int i = 0; i < pixels.Length; i += 4)
        {
            if (pixels[i] == 0) { black.Add(i / 4); }
        }

        return black;
    }
}
