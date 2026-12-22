// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  The Ensoniq 5503 as the <em>Apple IIGS Hardware Reference</em>, second edition, chapter 5 [1], the <em>Toolbox
///  Reference</em>, volume 3, chapter 47 [2] and <em>Apple IIGS Technical Note</em> #11 [3] give it.
/// </summary>
[TestClass]
public class Es5503Tests
{
    private const byte Frequency = 0x00;
    private const byte FrequencyHigh = 0x20;
    private const byte Volume = 0x40;
    private const byte Data = 0x60;
    private const byte Pointer = 0x80;
    private const byte Control = 0xA0;
    private const byte Size = 0xC0;
    private const byte Interrupts = 0xE0;
    private const byte Enable = 0xE1;
    private const byte FreeRun = 0x00;
    private const byte OneShot = 0x02;
    private const byte Sync = 0x04;
    private const byte Swap = 0x06;
    private const byte Halted = 0x01;
    private const byte InterruptAtEnd = 0x08;

    // A chip whose memory's bytes are their addresses' low ones, but 1 at the start of a page, with every oscillator
    // at full volume and a byte a scan through 256 bytes.
    private static Es5503 Chip(int oscillators)
    {
        Es5503 chip = new();
        for (int i = 0; i < Es5503.MemorySize; i++) { chip.Memory[i] = (byte)Math.Max(1, i & 0xFF); }
        for (int i = 0; i < 32; i++)
        {
            chip.Write((byte)(FrequencyHigh + i), 0x02);
            chip.Write((byte)(Volume + i), 0xFF);
            chip.Write((byte)(Pointer + i), (byte)i);
        }

        chip.Write(Enable, (byte)((oscillators - 1) << 1));
        return chip;
    }

    private static void Scan(Es5503 chip, int scans = 1)
    {
        for (int i = 0; i < scans * (chip.EnabledOscillators + 2); i++) { chip.Service(); }
    }

    /// <summary>
    ///  Register <c>$E1</c> enables one oscillator to 32, as Apple's ROM uses it, and a scan takes two services more
    ///  than those enabled [1, "The Frequency High and Frequency Low registers"].
    /// </summary>
    /// <param name="value">The register's value.</param>
    /// <param name="oscillators">The oscillators enabled.</param>
    [TestMethod]
    [DataRow((byte)0x00, 1)]
    [DataRow((byte)0x02, 2)]
    [DataRow((byte)0x3E, 32)]
    public void AScanIsTheOscillatorsAndTwoMore(byte value, int oscillators)
    {
        Es5503 chip = Chip(oscillators: 32);
        for (int i = 0; i < 32; i++) { chip.Memory[(i << 8) | 1] = 0x99; }
        chip.Write(Enable, value);
        chip.EnabledOscillators.Should().Be(oscillators);
        chip.Write((byte)(Control + oscillators - 1), FreeRun);
        byte data = (byte)(Data + oscillators - 1);
        for (int i = 0; i < oscillators; i++) { chip.Service(); }
        chip.Read(data).Should().Be(1);
        for (int i = 0; i < oscillators + 1; i++) { chip.Service(); }
        chip.Read(data).Should().Be(1, "two services are nobody's");
        chip.Service();
        chip.Read(data).Should().Be(0x99);
    }

    /// <summary>
    ///  A table of 256 bytes to 32K is read by the accumulator's bits that Figure 5-7 gives, above the page address's
    ///  bits it leaves [1].
    /// </summary>
    /// <param name="size">The table's size and the resolution.</param>
    /// <param name="address">
    ///  The address reached by the accumulator's value, <c>$A5A500</c> less the bits past the table's end.
    /// </param>
    [TestMethod]
    [DataRow((byte)0x07, 0xFFA5)]
    [DataRow((byte)0x00, 0xFFD2)]
    [DataRow((byte)0x0F, 0xFF4B)]
    [DataRow((byte)0x08, 0xFFA5)]
    [DataRow((byte)0x24, 0xF2D2)]
    [DataRow((byte)0x3F, 0xD2D2)]
    [DataRow((byte)0x38, 0xE940)]
    public void TheTableTakesTheAccumulatorsHighBits(byte size, int address)
    {
        // The steps to the accumulator's value, below the table's end for the resolution.
        int resolution = size & 7;
        uint accumulator = 0xA5_A500u & ((1u << (17 + resolution)) - 1);
        Es5503 chip = Chip(oscillators: 1);
        chip.Memory.Fill(0x11);
        chip.Memory[address] = 0x77;
        chip.Write(Size, size);
        chip.Write(Pointer, 0xFF);
        chip.Write(Frequency, 0x00);
        chip.Write(FrequencyHigh, 0x00);
        chip.Write(Control, FreeRun);
        Scan(chip);
        for (uint left = accumulator; left > 0;)
        {
            ushort step = (ushort)Math.Min(left, 0xFF00);
            chip.Write(Frequency, (byte)step);
            chip.Write(FrequencyHigh, (byte)(step >> 8));
            Scan(chip);
            left -= step;
        }

        chip.Read(Data).Should().Be(0x77);
    }

    /// <summary>
    ///  A free-running oscillator starts its table again at the end, with an interrupt if it is enabled [2, "Control
    ///  register"], and keeps the part of a step past the end.
    /// </summary>
    [TestMethod]
    public void AFreeRunningOscillatorGoesOn()
    {
        Es5503 chip = Chip(oscillators: 1);
        chip.Write(FrequencyHigh, 0x06);
        chip.Write(Control, FreeRun | InterruptAtEnd);
        Scan(chip, 86);
        chip.Read(Data).Should().Be(0xFF);
        chip.InterruptRequest.Should().BeFalse();
        Scan(chip);
        chip.Read(Data).Should().Be(2);
        chip.InterruptRequest.Should().BeTrue();
        chip.Read(Control).Should().Be(FreeRun | InterruptAtEnd);
    }

    /// <summary>
    ///  A one-shot oscillator plays its table once and halts, silent [1].
    /// </summary>
    [TestMethod]
    public void AOneShotOscillatorHalts()
    {
        Es5503 chip = Chip(oscillators: 1);
        chip.Write(Control, OneShot);
        Scan(chip, 256);
        chip.Read(Data).Should().Be(0xFF);
        chip.Read(Control).Should().Be(OneShot);
        chip.Level.Should().BeGreaterThan(0);
        Scan(chip);
        chip.Read(Control).Should().Be(OneShot | Halted);
        chip.Level.Should().Be(0);
        chip.InterruptRequest.Should().BeFalse("its interrupt is off");

        chip.Write(Control, OneShot);
        Scan(chip);
        chip.Read(Data).Should().Be(1, "it starts at the table's beginning");
    }

    /// <summary>
    ///  A sample of 0 halts an oscillator in any mode [1], with its interrupt [2].
    /// </summary>
    /// <param name="mode">The mode.</param>
    [TestMethod]
    [DataRow(FreeRun)]
    [DataRow(OneShot)]
    [DataRow(Sync)]
    [DataRow(Swap)]
    public void ASampleOfZeroHalts(byte mode)
    {
        Es5503 chip = Chip(oscillators: 2);
        chip.Memory[0x0003] = 0;
        chip.Write(Control + 1, FreeRun | Halted);
        chip.Write(Control, (byte)(mode | InterruptAtEnd));
        Scan(chip, 3);
        chip.Read(Control).Should().Be((byte)(mode | InterruptAtEnd));
        Scan(chip);
        chip.Read(Control).Should().Be((byte)(mode | InterruptAtEnd | Halted));
        chip.Read(Data).Should().Be(0);
        chip.Read(Interrupts).Should().Be(0x41);
        chip.Read(Control + 1).Should().Be(mode == Swap ? FreeRun : (byte)(FreeRun | Halted));
    }

    /// <summary>
    ///  An even oscillator in one-shot mode plays its table again while its mate is in swap mode, as MAME has it from
    ///  the hardware, and, by this model's own reading, at a sample of 0 too. The odd one does not.
    /// </summary>
    [TestMethod]
    public void AOneShotRepeatsBesideASwap()
    {
        Es5503 chip = Chip(oscillators: 2);
        chip.Write(Control, OneShot | InterruptAtEnd);
        chip.Write(Control + 1, Swap | Halted);
        Scan(chip, 256);
        chip.InterruptRequest.Should().BeFalse();
        Scan(chip);
        chip.Read(Control).Should().Be(OneShot | InterruptAtEnd);
        chip.Read(Data).Should().Be(1);
        chip.Read(Interrupts).Should().Be(0x41);
        chip.Memory[0x0002] = 0;
        Scan(chip, 2);
        chip.Read(Data).Should().Be(0);
        Scan(chip, 2);
        chip.Read(Interrupts).Should().Be(0x41);
        chip.Read(Control).Should().Be(OneShot | InterruptAtEnd);
        chip.Read(Data).Should().Be(1);

        chip.Write(Control, Swap | Halted);
        chip.Write(Control + 1, OneShot);
        Scan(chip, 257);
        chip.Read(Control + 1).Should().Be(OneShot | Halted);
    }

    /// <summary>
    ///  Setting the halt bit of a running oscillator in swap mode clears its mate's [2, "Control register"]. It
    ///  interrupts if that was and stays enabled, as in MAME. Halted into free-run mode an oscillator only halts, and
    ///  one already halted does nothing more.
    /// </summary>
    [TestMethod]
    public void AProgramsHaltSwaps()
    {
        Es5503 chip = Chip(oscillators: 2);
        chip.Write(Control + 1, Swap | Halted);
        chip.Write(Control, Swap);
        Scan(chip, 10);
        chip.Write(Control, Swap | InterruptAtEnd | Halted);
        chip.Read(Control + 1).Should().Be(Swap);
        Scan(chip);
        chip.Read(Data + 1).Should().Be(1);
        chip.InterruptRequest.Should().BeFalse();
        chip.Write(Control + 1, Swap | InterruptAtEnd);
        chip.Write(Control + 1, OneShot | InterruptAtEnd | Halted);
        chip.Read(Control).Should().Be(Swap | InterruptAtEnd);
        Scan(chip);
        chip.Read(Interrupts).Should().Be(0x43);
        chip.Write(Control, Swap | InterruptAtEnd | Halted);
        Scan(chip, 4);
        chip.Read(Interrupts).Should().Be(0x41);

        chip.Write(Control + 1, FreeRun | InterruptAtEnd);
        chip.Write(Control + 1, FreeRun | InterruptAtEnd | Halted);
        chip.Read(Control).Should().Be(Swap | InterruptAtEnd | Halted);
        chip.Level.Should().Be(0);
        chip.Write(Control, Swap | InterruptAtEnd | Halted);
        chip.Read(Control + 1).Should().Be(FreeRun | InterruptAtEnd | Halted);
        Scan(chip, 4);
        chip.InterruptRequest.Should().BeFalse();

        chip.Write(Control, Swap | InterruptAtEnd);
        chip.Write(Control, Swap | Halted);
        chip.Read(Control + 1).Should().Be(FreeRun | InterruptAtEnd);
        Scan(chip, 4);
        chip.InterruptRequest.Should().BeFalse();
    }

    /// <summary>
    ///  A pair in swap mode takes turns [1]. The higher one starts in the scan the lower one ends in, but the lower one
    ///  only in the scan after the higher one ends, which leaves a scan of silence [3].
    /// </summary>
    [TestMethod]
    public void SwappingBackLeavesAGap()
    {
        Es5503 chip = Chip(oscillators: 4);
        chip.Memory[..0x200].Fill(0xC0);
        chip.Write(Control, Swap);
        chip.Write(Control + 1, Swap | Halted);
        Scan(chip, 256);
        float level = chip.Level;
        level.Should().BeGreaterThan(0);
        for (int scan = 0; scan < 256; scan++)
        {
            Scan(chip);
            chip.Level.Should().Be(level);
            chip.Read(Control).Should().Be(Swap | Halted);
            chip.Read(Control + 1).Should().Be(Swap);
        }

        Scan(chip);
        chip.Level.Should().Be(0);
        chip.Read(Control).Should().Be(Swap);
        Scan(chip);
        chip.Level.Should().Be(level);
    }

    /// <summary>
    ///  An oscillator in swap mode starts one in free-run mode, as the Note Synthesizer uses a pair [2, "Control
    ///  register"], which then runs on.
    /// </summary>
    [TestMethod]
    public void SwapModeStartsAFreeRunningMate()
    {
        Es5503 chip = Chip(oscillators: 2);
        chip.Write(Control, Swap);
        chip.Write(Control + 1, FreeRun | Halted);
        Scan(chip, 257);
        chip.Read(Control).Should().Be(Swap | Halted);
        chip.Read(Control + 1).Should().Be(FreeRun);
        chip.Read(Data + 1).Should().Be(1);
        Scan(chip, 600);
        chip.Read(Control).Should().Be(Swap | Halted);
        chip.Read(Control + 1).Should().Be(FreeRun);
    }

    /// <summary>
    ///  In sync mode the odd oscillator of a pair starts its table with the even one [1].
    /// </summary>
    [TestMethod]
    public void SyncModeStartsTheOddOscillatorAgain()
    {
        Es5503 chip = Chip(oscillators: 2);
        chip.Write(FrequencyHigh + 1, 0x03);
        chip.Write(Control, Sync);
        chip.Write(Control + 1, Sync);
        Scan(chip, 256);
        chip.Read(Data + 1).Should().Be(255 * 3 / 2 % 256);
        Scan(chip);
        chip.Read(Data).Should().Be(1);
        chip.Read(Data + 1).Should().Be(1);
        Scan(chip, 4);
        chip.Read(Data).Should().Be(4);
        chip.Read(Data + 1).Should().Be(6);
    }

    /// <summary>
    ///  The interrupt register has the oscillator's number in bits 1 to 5 and bit 7 clear [1, Table 5-3]. Reading it
    ///  clears the interrupt, and the next one waiting comes.
    /// </summary>
    [TestMethod]
    public void InterruptsComeOneAtATime()
    {
        Es5503 chip = Chip(oscillators: 32);
        chip.Write(Control + 5, OneShot | InterruptAtEnd);
        chip.Write(Control + 30, OneShot | InterruptAtEnd);
        Scan(chip, 256);
        chip.Read(Interrupts).Should().Be(0xFF);
        Scan(chip, 2);
        chip.InterruptRequest.Should().BeTrue();
        chip.Peek(Interrupts).Should().Be(0x4B);
        chip.Read(Interrupts).Should().Be(0x4B);
        chip.InterruptRequest.Should().BeFalse();
        chip.Read(Interrupts).Should().Be(0xCB);
        Scan(chip);
        chip.Read(Interrupts).Should().Be(0x7D);
        Scan(chip);
        chip.InterruptRequest.Should().BeFalse();
    }

    /// <summary>
    ///  A level is the sample's distance from <c>$80</c> times the volume [1], as its share of a scan, of which the
    ///  highest oscillator has three services, as in MAME.
    /// </summary>
    [TestMethod]
    public void LevelsAddUp()
    {
        Es5503 chip = Chip(oscillators: 2);
        chip.Memory[0x0000] = 0xC0;
        chip.Memory[0x0100] = 0x40;
        chip.Write(Volume + 1, 0x33);
        chip.Write(Control, FreeRun);
        Scan(chip);
        chip.Level.Should().BeApproximately(0.5f / 4, precision: 0.0001f);
        chip.Write(Control, Halted);
        chip.Write(Control + 1, FreeRun);
        Scan(chip);
        chip.Level.Should().BeApproximately(-0.5f * 0.2f * 3 / 4, precision: 0.0001f);
        chip.Write(Enable, 0x00);
        chip.Level.Should().Be(0, "an oscillator not enabled is silent");
    }

    /// <summary>
    ///  The bits of the registers that the self-test of Apple's ROM 01 checks read back (its masks are at
    ///  <c>$FF7E79</c>, and leave out the data, a table size's bit 7, and the control's halt and interrupt bits), the
    ///  converter reads silence, and a reset halts every oscillator.
    /// </summary>
    [TestMethod]
    public void RegistersReadBack()
    {
        Es5503 chip = new();
        byte[] masks = [0xFF, 0xFF, 0xFF, 0x00, 0xFF, 0xF6, 0x7F];
        for (int register = 0; register < 0xE0; register++)
        {
            byte mask = masks[register >> 5];
            chip.Write((byte)register, (byte)(0xA5 & mask));
            chip.Read((byte)register).Should().Be((byte)(0xA5 & mask));
            chip.Write((byte)register, (byte)~(0xA5 & mask));
            (chip.Read((byte)register) & mask).Should().Be(~0xA5 & mask);
        }

        chip.Read(0xE2).Should().Be(0x80);
        chip.Write(Control + 7, FreeRun);
        chip.Write(Enable, 0x3E);
        chip.Reset();
        chip.EnabledOscillators.Should().Be(1);
        for (int i = 0; i < 32; i++) { (chip.Read((byte)(Control + i)) & Halted).Should().Be(Halted); }
    }
}
