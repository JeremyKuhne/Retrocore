// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Pic1650;

namespace Retrocore.Tests;

/// <summary>
///  The PIC1654 core on hand-assembled programs, with the examples of General Instrument's <em>PIC Series
///  Microcomputer Data Manual</em> (1983) where it gives their results. File registers here are in hexadecimal, and
///  the manual's in octal.
/// </summary>
[TestClass]
public class Pic1654ProcessorTests
{
    private const int Carry = 1;
    private const int DigitCarry = 2;
    private const int Zero = 4;
    private const int StatusBits = Carry | DigitCarry | Zero;

    /// <summary>
    ///  Reset starts at the last word of ROM with the ports' latches high, and keeps the other registers; the ROM must
    ///  be 512 words of 12 bits.
    /// </summary>
    [TestMethod]
    public void ResetStartsAtTheLastWord()
    {
        Pic1654Processor<Pic1654TestPins> pic = Pic(0xC5A, 0x030, 0x025, 0x026);
        pic.Pins.LatchA.Should().Be(0x0A);
        pic.Pins.LatchB.Should().Be(0x5A);

        pic.Reset();
        pic.ProgramCounter.Should().Be(0x1FF);
        pic.Pins.LatchA.Should().Be(0x0F);
        pic.Pins.LatchB.Should().Be(0xFF);
        pic.File[0x10].Should().Be(0x5A);
        pic.W.Should().Be(0x5A);

        Action wrongSize = () => _ = new Pic1654Processor<Pic1654TestPins>(new ushort[0x100], new());
        wrongSize.Should().Throw<ArgumentException>();
        ushort[] wide = new ushort[0x200];
        wide[7] = 0x1000;
        Action wrongWidth = () => _ = new Pic1654Processor<Pic1654TestPins>(wide, new());
        wrongWidth.Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  Addition and subtraction give the sum or difference, the carry, the digit carry and the zero bit of the
    ///  manual's section 3.2.2, where a subtraction's carry is set if nothing was borrowed.
    /// </summary>
    /// <param name="operation">The instruction, on register $10 into W.</param>
    /// <param name="file">What the register holds.</param>
    /// <param name="w">What W holds.</param>
    /// <param name="result">The result.</param>
    /// <param name="status">The three status bits.</param>
    [TestMethod]
    [DataRow(0x1D0, 0xA2, 0x4F, 0xF1, DigitCarry, DisplayName = "ADDWF, the manual's example")]
    [DataRow(0x1D0, 0xF0, 0x10, 0x00, Carry | Zero, DisplayName = "ADDWF to zero")]
    [DataRow(0x090, 0x44, 0x28, 0x1C, Carry, DisplayName = "SUBWF, the manual's first example")]
    [DataRow(0x090, 0x28, 0x44, 0xE4, DigitCarry, DisplayName = "SUBWF, the manual's second example")]
    [DataRow(0x090, 0x28, 0x28, 0x00, Carry | DigitCarry | Zero, DisplayName = "SUBWF, the manual's third example")]
    public void ArithmeticSetsTheStatus(int operation, int file, int w, int result, int status)
    {
        Pic1654Processor<Pic1654TestPins> pic = Pic(0xC00 | file, 0x030, 0xC00 | w, operation);
        pic.W.Should().Be((byte)result);
        (pic.Status & StatusBits).Should().Be(status);
        pic.File[0x10].Should().Be((byte)file, "the result went to W");
    }

    /// <summary>
    ///  The other operations on a register give their results, to it or to W, and change only their status bits: the
    ///  zero bit, the carry for the rotations, and none for the swap and the counts that skip.
    /// </summary>
    /// <param name="operation">The instruction, on register $10.</param>
    /// <param name="file">What the register holds; W holds $3C, and all three status bits are set.</param>
    /// <param name="result">The result.</param>
    /// <param name="status">The three status bits after.</param>
    [TestMethod]
    [DataRow(0x0D0, 0x01, 0x00, StatusBits, DisplayName = "DECF")]
    [DataRow(0x110, 0x81, 0xBD, Carry | DigitCarry, DisplayName = "IORWF")]
    [DataRow(0x150, 0xC3, 0x00, StatusBits, DisplayName = "ANDWF")]
    [DataRow(0x190, 0xFF, 0xC3, Carry | DigitCarry, DisplayName = "XORWF")]
    [DataRow(0x210, 0x12, 0x12, Carry | DigitCarry, DisplayName = "MOVF")]
    [DataRow(0x250, 0x76, 0x89, Carry | DigitCarry, DisplayName = "COMF, the manual's example")]
    [DataRow(0x290, 0x57, 0x58, Carry | DigitCarry, DisplayName = "INCF, the manual's example")]
    [DataRow(0x2D0, 0x02, 0x01, StatusBits, DisplayName = "DECFSZ")]
    [DataRow(0x310, 0x34, 0x9A, DigitCarry | Zero, DisplayName = "RRF")]
    [DataRow(0x350, 0x35, 0x6B, DigitCarry | Zero, DisplayName = "RLF")]
    [DataRow(0x390, 0x59, 0x95, StatusBits, DisplayName = "SWAPF")]
    [DataRow(0x3D0, 0xF0, 0xF1, StatusBits, DisplayName = "INCFSZ")]
    public void FileOperationsGiveTheirResults(int operation, int file, int result, int status)
    {
        int[] setUp = [0xC00 | file, 0x030, 0xC07, 0x023, 0xC3C];
        Pic1654Processor<Pic1654TestPins> toW = Pic([.. setUp, operation]);
        toW.W.Should().Be((byte)result);
        toW.File[0x10].Should().Be((byte)file);
        (toW.Status & StatusBits).Should().Be(status);

        Pic1654Processor<Pic1654TestPins> toFile = Pic([.. setUp, operation | 0x20]);
        toFile.File[0x10].Should().Be((byte)result);
        toFile.W.Should().Be(0x3C);
        (toFile.Status & StatusBits).Should().Be(status);
    }

    /// <summary>
    ///  Literals load W and combine with it, CLRW and CLRF clear, and the undefined words do nothing.
    /// </summary>
    [TestMethod]
    public void LiteralsAndClears()
    {
        Pic(0xC49, 0xE0F).W.Should().Be(0x09, "ANDLW, the manual's example");
        Pic(0xC6E, 0xD80).W.Should().Be(0xEE, "IORLW, the manual's example");
        Pic1654Processor<Pic1654TestPins> equal = Pic(0xCC7, 0xFC7);
        equal.W.Should().Be(0);
        (equal.Status & Zero).Should().Be(Zero);

        Pic1654Processor<Pic1654TestPins> pic = Pic(0xC55, 0x030, 0x031, 0x070, 0x01F, 0x000);
        pic.File[0x10].Should().Be(0);
        pic.File[0x11].Should().Be(0x55);
        pic.W.Should().Be(0x55, "an undefined word does nothing");
        Pic(0xC55, 0x040).W.Should().Be(0);
    }

    /// <summary>
    ///  Bits are set, cleared and tested, and a taken skip costs a second cycle.
    /// </summary>
    [TestMethod]
    public void BitsSetClearAndSkip()
    {
        // BSF 10,3; BCF 10,0; BTFSC 10,0 (skips); BTFSS 10,3 (skips); BTFSC 10,3 (doesn't); MOVLW 1.
        Pic1654Processor<Pic1654TestPins> pic =
            Load(new(), steps: 8, [0xC01, 0x030, 0x570, 0x410, 0x610, 0xCEE, 0x770, 0xCEE, 0x670, 0xC01]);

        pic.File[0x10].Should().Be(0x08);
        pic.ProgramCounter.Should().Be(10);
        pic.W.Should().Be(0x01, "both literals were skipped");
        pic.Cycles.Should().Be(2 + 8 + 2, "the jump to the program took two, and so did the taken skips");
    }

    /// <summary>
    ///  Calls nest two deep, a return leaves its literal in W, a third call loses the first return address, and each
    ///  takes two cycles.
    /// </summary>
    [TestMethod]
    public void CallsReturnThroughTwoLevels()
    {
        ushort[] rom = new ushort[0x200];
        rom[0x1FF] = 0xB00;     // GOTO 100
        rom[0x100] = 0x910;     // CALL 10
        rom[0x10] = 0x920;      // CALL 20
        rom[0x20] = 0x855;      // RETLW 55
        rom[0x11] = 0x8AA;      // RETLW AA
        Pic1654Processor<Pic1654TestPins> pic = new(rom, new());
        Step(pic, 3);
        pic.ProgramCounter.Should().Be(0x20);
        pic.Stack.Should().Be((0x11, 0x101));
        pic.Step().Should().Be(2);
        pic.W.Should().Be(0x55);
        pic.ProgramCounter.Should().Be(0x11);
        pic.Step();
        pic.W.Should().Be(0xAA);
        pic.ProgramCounter.Should().Be(0x101, "the stack is nine bits wide");
        pic.Cycles.Should().Be(10);

        rom[0x20] = 0x930;      // CALL 30
        pic = new(rom, new());
        Step(pic, 4);
        pic.Stack.Should().Be((0x21, 0x11));
    }

    /// <summary>
    ///  A write to F2 jumps within the first 256 words in two cycles, and a read of it gives the next instruction's
    ///  address: a computed jump.
    /// </summary>
    [TestMethod]
    public void ProgramCounterIsARegister()
    {
        // MOVLW 3; ADDWF 2: to 2 + 3.
        Pic1654Processor<Pic1654TestPins> pic = Pic(0xC03, 0x1E2);
        pic.ProgramCounter.Should().Be(5);
        pic.Cycles.Should().Be(2 + 1 + 2);

        ushort[] rom = new ushort[0x200];
        rom[0x1FF] = 0xB80;     // GOTO 180
        rom[0x180] = 0x202;     // MOVF 2,W
        rom[0x181] = 0x022;     // MOVWF 2
        pic = new(rom, new());
        Step(pic, 2);
        pic.W.Should().Be(0x81);
        pic.Step();
        pic.ProgramCounter.Should().Be(0x081, "the ninth bit is always 0");
    }

    /// <summary>
    ///  F0 is the register F4 selects, F4's upper bits read as ones, and the manual's loop that clears the file ends
    ///  as F4 goes past the last register.
    /// </summary>
    [TestMethod]
    public void FileSelectReachesEveryRegister()
    {
        Pic1654Processor<Pic1654TestPins> pic = Pic(0xC17, 0x024, 0xC99, 0x020, 0x204);
        pic.File[0x17].Should().Be(0x99);
        pic.W.Should().Be(0xF7);
        Pic(0xC00, 0x024, 0xC99, 0x200).W.Should().Be(0, "F0 through itself is no register");

        // Section 3's program: MOVLW 5; MOVWF 4; LOOP: CLRF 0; INCFSZ 4; GOTO LOOP; MOVF 4,W.
        ushort[] rom = [0xC05, 0x024, 0x060, 0x3E4, 0xA02, 0x204, .. new ushort[0x1F9], 0xA00];
        rom[0x1FF] = 0xA00;
        pic = new(rom, new());
        while (pic.ProgramCounter != 6) { pic.Step(); }
        pic.W.Should().Be(0xE0, "the manual gives 340 octal");
        pic.Pins.LatchB.Should().Be(0);
        pic.File[0x1F].Should().Be(0);
    }

    /// <summary>
    ///  A port reads its pins, which either side can pull low, and a change of one bit writes back the others as they
    ///  read, so an input that is low is latched low, as the manual's section 3.7 warns. Port A's upper half reads 0.
    /// </summary>
    [TestMethod]
    public void PortsReadTheirPins()
    {
        Pic1654TestPins pins = new() { OutsideA = 0xFD, OutsideB = 0xFE };
        Pic1654Processor<Pic1654TestPins> pic = Pic(pins, 0xCFB, 0x025, 0x205);
        pic.W.Should().Be(0x09);
        pins.LatchA.Should().Be(0x0B);

        // BCF 6,5 with bit 0 pulled low from outside; then the outside lets go.
        pic = Load(pins, steps: 1, [0x4A6, 0x206]);
        pins.LatchB.Should().Be(0xDE);
        pins.OutsideB = 0xFF;
        pic.Step();
        pic.W.Should().Be(0xDE);
    }

    /// <summary>
    ///  F1 counts the falling edges of the RTCC pin, past 255 to 0 without a carry, and can be written.
    /// </summary>
    [TestMethod]
    public void CounterCountsEdges()
    {
        Pic1654Processor<Pic1654TestPins> pic = Pic(0xCFF, 0x021);
        pic.CountExternal();
        pic.CountExternal();
        pic.File[1].Should().Be(1);
        (pic.Status & StatusBits).Should().Be(0);
    }

    private static Pic1654Processor<Pic1654TestPins> Pic(params int[] program) => Pic(new Pic1654TestPins(), program);

    // Runs a straight program.
    private static Pic1654Processor<Pic1654TestPins> Pic(Pic1654TestPins pins, params int[] program) =>
        Load(pins, program.Length, program);

    // The program is at 0, where the last word jumps.
    private static Pic1654Processor<Pic1654TestPins> Load(Pic1654TestPins pins, int steps, int[] program)
    {
        ushort[] rom = new ushort[0x200];
        for (int i = 0; i < program.Length; i++) { rom[i] = (ushort)program[i]; }
        rom[0x1FF] = 0xA00;
        Pic1654Processor<Pic1654TestPins> pic = new(rom, pins);
        Step(pic, steps + 1);
        return pic;
    }

    private static void Step(Pic1654Processor<Pic1654TestPins> pic, int steps)
    {
        for (int i = 0; i < steps; i++) { pic.Step(); }
    }
}
