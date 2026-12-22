// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Apple2gs;
using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  The Apple IIgs's registers for the keyboard, the interrupts and the clock, and the interrupts through the
///  processor, as the documents numbered in <c>docs/backlog/AppleIIgs.md</c> give them.
/// </summary>
[TestClass]
public class Apple2gsDeviceTests
{
    private const uint AdbData = 0xC026;
    private const uint AdbStatus = 0xC027;

    // The program starts at $FF00 with the interrupt handler at $FF40, both in every bank's language card area.
    private static byte[] Rom(ReadOnlySpan<byte> program, ReadOnlySpan<byte> handler)
    {
        byte[] rom = new byte[0x2_0000];
        program.CopyTo(rom.AsSpan(0x1_FF00));
        handler.CopyTo(rom.AsSpan(0x1_FF40));
        rom[0x1_FFFC] = 0x00;
        rom[0x1_FFFD] = 0xFF;
        rom[0x1_FFFE] = 0x40;
        rom[0x1_FFFF] = 0xFF;
        return rom;
    }

    // A machine that does nothing but wait.
    private static Apple2gsMachine Machine() => new(Apple2gsRomVersion.Rom01, Rom([0x4C, 0x00, 0xFF], []));

    // A machine that enables an interrupt in a register and counts its interrupts at $10, clearing each.
    private static Apple2gsMachine Counting(ushort enable, byte value, ushort clear) => new(
        Apple2gsRomVersion.Rom01,
        Rom(
            [0x64, 0x10, 0xA9, value, 0x8D, (byte)enable, (byte)(enable >> 8), 0x58, 0x4C, 0x08, 0xFF],
            [0xE6, 0x10, 0x9C, (byte)clear, (byte)(clear >> 8), 0x40]));

    private static void Run(Apple2gsMachine machine, double seconds)
    {
        ulong end = machine.Bus.Clock.Now + (ulong)(seconds * 157_500_000 / 11);
        while (machine.Bus.Clock.Now < end) { machine.StepCycle(); }
    }

    private static byte Read(Apple2gsMachine machine, uint address)
    {
        machine.Bus.Read(address, Cpu.W65C816.W65C816BusAccess.Data, out byte value);
        return value;
    }

    private static void Write(Apple2gsMachine machine, uint address, byte value) =>
        machine.Bus.Write(address, Cpu.W65C816.W65C816BusAccess.Data, value);

    // Gives the microcontroller a command and returns its answer.
    private static byte[] Command(Apple2gsMachine machine, params byte[] bytes)
    {
        foreach (byte value in bytes)
        {
            Write(machine, AdbData, value);
            for (int i = 0; (Read(machine, AdbStatus) & 0x01) != 0; i++)
            {
                i.Should().BeLessThan(10_000, "the microcontroller takes the byte");
                machine.StepCycle();
            }
        }

        List<byte> answer = [];
        for (int quiet = 0; quiet < 2_000; quiet++)
        {
            machine.StepCycle();
            if ((Read(machine, AdbStatus) & 0x20) == 0) { continue; }
            answer.Add(Read(machine, AdbData));
            quiet = 0;
        }

        return [.. answer];
    }

    /// <summary>
    ///  A key sets the strobe at <c>$C000</c> until <c>$C010</c> is read, and the status register's own flag until the
    ///  key or the status is read [1 ch. 6, Table 6-7].
    /// </summary>
    [TestMethod]
    public void AKeySetsTheStrobeAndTheFlag()
    {
        AdbGlu glu = new();
        glu.SendKey((byte)'A');
        glu.Peek(0xC000).Should().Be(0xC1);
        glu.Status.Should().Be(0x08);
        glu.Read(0xC000).Should().Be(0xC1);
        glu.Status.Should().Be(0);
        glu.KeyWaiting.Should().BeTrue();

        glu.AnyKeyDown = true;
        glu.Read(0xC010).Should().Be(0xC1);
        glu.Read(0xC000).Should().Be(0x41);

        glu.SendKey((byte)'B');
        glu.Read(0xC027).Should().Be(0x08);
        glu.Read(0xC027).Should().Be(0);
        glu.Read(0xC000).Should().Be(0xC2);
    }

    /// <summary>
    ///  The mouse register gives two bytes, with the status register telling which is next, and is empty after both.
    /// </summary>
    [TestMethod]
    public void TheMouseRegisterGivesTwoBytes()
    {
        AdbGlu glu = new();
        glu.SendMouse(0x81, 0x02);
        glu.Status.Should().Be(0x80);
        glu.Read(0xC024).Should().Be(0x81);
        glu.Status.Should().Be(0x82);
        glu.Read(0xC024).Should().Be(0x02);
        glu.Status.Should().Be(0);
    }

    /// <summary>
    ///  The command and data registers each have a full flag, and only the status register's enables can be written.
    /// </summary>
    [TestMethod]
    public void CommandAndDataHaveFullFlags()
    {
        AdbGlu glu = new();
        glu.WriteCommand(0x0D);
        glu.Status.Should().Be(0x01);
        glu.TakeCommand().Should().Be(0x0D);
        glu.SendData(0x55);
        glu.Status.Should().Be(0x20);
        glu.Peek(0xC026).Should().Be(0x55);
        glu.DataFull.Should().BeTrue("looking changes nothing");
        glu.Read(0xC026).Should().Be(0x55);
        glu.DataFull.Should().BeFalse();
        glu.WriteStatus(0xFF);
        glu.Status.Should().Be(0x54);
    }

    /// <summary>
    ///  Each full register requests an interrupt only while its own enable is set.
    /// </summary>
    /// <param name="enable">The enable's bit.</param>
    [TestMethod]
    [DataRow((byte)0x40)]
    [DataRow((byte)0x10)]
    [DataRow((byte)0x04)]
    public void AFullRegisterInterruptsWhenEnabled(byte enable)
    {
        AdbGlu glu = new();
        glu.SendMouse(0, 0);
        glu.SendData(0);
        glu.SendKey(0);
        glu.InterruptRequest.Should().BeFalse();
        glu.WriteStatus(enable);
        glu.InterruptRequest.Should().BeTrue();
        switch (enable)
        {
            case 0x40: glu.Read(0xC024); glu.Read(0xC024); break;
            case 0x10: glu.Read(0xC026); break;
            default: glu.Read(0xC000); break;
        }

        glu.InterruptRequest.Should().BeFalse();
    }

    /// <summary>
    ///  Reading a switch's state at <c>$C011</c>-<c>$C01F</c> keeps the key's strobe, and writing there clears it.
    /// </summary>
    [TestMethod]
    public void WritingTheSwitchesStatesClearsTheStrobe()
    {
        Apple2gsMachine machine = Machine();
        machine.Bus.MegaII.Adb.SendKey((byte)'A');
        Read(machine, 0xC011);
        Read(machine, 0xC01F);
        Read(machine, 0xC000).Should().Be(0xC1);
        Write(machine, 0xC01F, 0);
        Read(machine, 0xC000).Should().Be(0x41);
    }

    /// <summary>
    ///  Typed keys reach <c>$C000</c> one at a time, each once the last is taken.
    /// </summary>
    [TestMethod]
    public void TypedKeysWaitForTheLast()
    {
        Apple2gsMachine machine = Machine();
        machine.QueueKey((byte)'H');
        machine.QueueKey((byte)'I');
        Run(machine, 0.001);
        Read(machine, 0xC000).Should().Be(0xC8);
        Run(machine, 0.001);
        Read(machine, 0xC000).Should().Be(0xC8);
        Read(machine, 0xC010);
        Run(machine, 0.001);
        Read(machine, 0xC000).Should().Be(0xC9);
    }

    /// <summary>
    ///  The microcontroller's own commands answer as [2 ch. 9] gives them.
    /// </summary>
    [TestMethod]
    public void TheMicrocontrollerAnswersItsCommands()
    {
        Apple2gsMachine machine = Machine();

        // Set and clear modes, then read them.
        Command(machine, 0x04, 0x13).Should().BeEmpty();
        Command(machine, 0x05, 0x02).Should().BeEmpty();
        Command(machine, 0x0A).Should().Equal(0x11);

        // Set and read the configuration.
        Command(machine, 0x06, 0x32, 0x12, 0x24).Should().BeEmpty();
        Command(machine, 0x0B).Should().Equal(0x32, 0x12, 0x24);

        // Write and read its RAM.
        Command(machine, 0x08, 0x51, 0xA5).Should().BeEmpty();
        Command(machine, 0x09, 0x51, 0x00).Should().Equal(0xA5);

        // Sync sets the modes and the configuration, and keeps the RAM.
        Command(machine, 0x07, 0x01, 0x32, 0x00, 0x33).Should().BeEmpty();
        Command(machine, 0x0A).Should().Equal(0x01);
        Command(machine, 0x0B).Should().Equal(0x32, 0x00, 0x33);
        Command(machine, 0x09, 0x51, 0x00).Should().Equal(0xA5);

        // The character sets and the layouts: a count, then their numbers.
        Command(machine, 0x0E).Should().Equal(8, 0, 1, 2, 3, 4, 5, 6, 7);
        Command(machine, 0x0F).Should().Equal(10, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9);

        // Abort does nothing, and a device that is not there gives no data.
        Command(machine, 0x01).Should().BeEmpty();
        Command(machine, 0xF3).Should().Equal(0x80);
    }

    /// <summary>
    ///  The buttons at <c>$C061</c>-<c>$C063</c> are the game port's, and the first two also the Command and Option
    ///  keys.
    /// </summary>
    [TestMethod]
    public void ButtonsAreTheGamePortsAndTheModifierKeys()
    {
        Apple2gsMachine machine = Machine();
        for (int button = 0; button < 3; button++)
        {
            Read(machine, 0xC061u + (uint)button).Should().Be(0);
            machine.Bus.MegaII.GamePort.SetButton(button, pressed: true);
            Read(machine, 0xC061u + (uint)button).Should().Be(0x80);
            machine.Bus.MegaII.GamePort.SetButton(button, pressed: false);
        }

        machine.Bus.MegaII.OpenApple = true;
        Read(machine, 0xC061).Should().Be(0x80);
        Read(machine, 0xC062).Should().Be(0);
        machine.Bus.MegaII.OpenApple = false;
        machine.Bus.MegaII.Option = true;
        Read(machine, 0xC061).Should().Be(0);
        Read(machine, 0xC062).Should().Be(0x80);
    }

    /// <summary>
    ///  An access to <c>$C070</c> starts the paddles' timers, which run at the Mega II's pace whatever the processor's.
    /// </summary>
    [TestMethod]
    public void PaddlesTimeInMegaIICycles()
    {
        Apple2gsMachine machine = Machine();
        machine.Bus.MegaII.GamePort.SetPaddle(1, 100);
        machine.Bus.MegaII.GamePort.SetPaddle(2, 0);
        Read(machine, 0xC070);
        ulong start = machine.Bus.Clock.Cycles;
        Read(machine, 0xC065).Should().Be(0x80);
        Read(machine, 0xC067).Should().Be(0x80);
        while (machine.Bus.Clock.Cycles < start + 1000) { machine.StepCycle(); }
        Read(machine, 0xC065).Should().Be(0x80);
        Read(machine, 0xC066).Should().Be(0);
        while (machine.Bus.Clock.Cycles < start + 1200) { machine.StepCycle(); }
        Read(machine, 0xC065).Should().Be(0);
        Read(machine, 0xC064).Should().Be(0x80, "a paddle with nothing connected runs on");
    }

    /// <summary>
    ///  The speaker sounds at 48,000 samples a second, and an access to <c>$C030</c> moves it.
    /// </summary>
    [TestMethod]
    public void TheSpeakerSounds()
    {
        Apple2gsMachine machine = Machine();
        Write(machine, 0xC03C, 0x0F);
        CollectingAudioSink sink = new();
        machine.Bus.MegaII.Audio.Sink = sink;
        Run(machine, 0.5);
        machine.Bus.MegaII.Audio.Flush();
        (sink.Samples.Length / 2).Should().BeInRange(23_999, 24_001);
        int still = sink.Samples.Length;
        float before = sink.Samples[^1];
        Read(machine, 0xC030);
        Run(machine, 0.001);
        machine.Bus.MegaII.Audio.Flush();
        float loud = sink.Samples[still + 10] - before;
        loud.Should().BeApproximately(0.5f, precision: 0.02f);

        Write(machine, 0xC03C, 0x07);
        Run(machine, 0.5);
        machine.Bus.MegaII.Audio.Flush();
        still = sink.Samples.Length;
        before = sink.Samples[^1];
        Read(machine, 0xC030);
        Run(machine, 0.001);
        machine.Bus.MegaII.Audio.Flush();
        (before - sink.Samples[still + 10]).Should().BeApproximately(loud / 2, precision: 0.02f);
    }

    /// <summary>
    ///  The Sound GLU reaches the RAM and the sound chip's registers, a read one behind, and moves its address on if
    ///  asked [1 ch. 5]. Its volume does not read [2 App. E].
    /// </summary>
    [TestMethod]
    public void TheSoundGluReadsOneBehind()
    {
        Apple2gsMachine machine = Machine();
        Write(machine, 0xC03C, 0x6F);
        Read(machine, 0xC03C).Should().Be(0x7F);
        Write(machine, 0xC03E, 0xFE);
        Write(machine, 0xC03F, 0x12);
        for (byte i = 1; i <= 3; i++) { Write(machine, 0xC03D, i); }
        (Read(machine, 0xC03F) << 8 | Read(machine, 0xC03E)).Should().Be(0x1301);
        machine.Bus.MegaII.Sound.Doc.Memory.Slice(0x12FE, 3).ToArray().Should().Equal(1, 2, 3);

        Write(machine, 0xC03E, 0xFE);
        Write(machine, 0xC03F, 0x12);
        Read(machine, 0xC03D);
        Read(machine, 0xC03D).Should().Be(1);
        Read(machine, 0xC03D).Should().Be(2);
        Read(machine, 0xC03D).Should().Be(3);

        Write(machine, 0xC03C, 0x00);
        Write(machine, 0xC03E, 0x45);
        Write(machine, 0xC03D, 0x99);
        Read(machine, 0xC03E).Should().Be(0x45);
        machine.Bus.MegaII.Sound.Doc.Peek(0x45).Should().Be(0x99);
        Read(machine, 0xC03D);
        Read(machine, 0xC03D).Should().Be(0x99);
    }

    /// <summary>
    ///  Two reads of the sound chip's interrupt register, which the ROM takes for each interrupt as a read is one
    ///  behind, get one interrupt and leave the next, however the services fall between them.
    /// </summary>
    [TestMethod]
    public void TwoReadsTakeOneInterrupt()
    {
        for (int delay = 0; delay < 120; delay++)
        {
            Apple2gsMachine machine = Machine();
            Es5503 doc = machine.Bus.MegaII.Sound.Doc;
            doc.Write(0xE1, 0x3E);
            for (byte i = 0; i < 32; i++) { doc.Write((byte)(0xA0 + i), 0x0A); }
            Run(machine, 0.0001);
            for (int i = 0; i < delay; i++) { machine.StepCycle(); }
            bool[] seen = new bool[32];
            for (int i = 0; i < 32; i++)
            {
                doc.InterruptRequest.Should().BeTrue();
                Write(machine, 0xC03E, 0xE0);
                Read(machine, 0xC03D);
                for (int cycle = 0; cycle < 4; cycle++) { machine.StepCycle(); }
                byte value = Read(machine, 0xC03D);
                (value & 0x80).Should().Be(0);
                seen[(value >> 1) & 0x1F] = true;
                Run(machine, 0.00005);
            }

            seen.Should().AllBeEquivalentTo(expectation: true);
            doc.InterruptRequest.Should().BeFalse();
        }
    }

    /// <summary>
    ///  The sound chip serves an oscillator every eight clocks of 7.16 MHz, and with all 32 enabled plays 26,320
    ///  samples a second [1 ch. 5]. It is heard, and its interrupt is the machine's.
    /// </summary>
    [TestMethod]
    public void TheSoundChipPlays()
    {
        Apple2gsMachine machine = Machine();
        Es5503 doc = machine.Bus.MegaII.Sound.Doc;
        for (int i = 0; i < 0x100; i++) { doc.Memory[i] = i < 0x80 ? (byte)0xC0 : (byte)0x40; }
        doc.Write(0xE1, 0x3E);
        doc.Write(0x20, 0x20);
        doc.Write(0x40, 0xFF);
        doc.Write(0xA0, 0x08);
        Write(machine, 0xC03C, 0x0F);
        CollectingAudioSink sink = new();
        machine.Bus.MegaII.Audio.Sink = sink;

        // 16 samples of the table a scan: 26,320 / 16 = 1,645 cycles and interrupts a second.
        int interrupts = 0;
        ulong end = machine.Bus.Clock.Now + 14_318_180;
        while (machine.Bus.Clock.Now < end)
        {
            machine.StepCycle();
            if (!machine.Bus.MegaII.InterruptRequest) { continue; }
            doc.Read(0xE0).Should().Be(0x41);
            interrupts++;
        }

        interrupts.Should().BeInRange(1643, 1646);
        machine.Bus.MegaII.Audio.Flush();
        ReadOnlySpan<float> samples = sink.Samples[(sink.Samples.Length / 2)..];
        int rises = 0;
        for (int i = 2; i < samples.Length; i += 2)
        {
            if (samples[i - 2] < 0 && samples[i] >= 0) { rises++; }
        }

        rises.Should().BeInRange(820, 824);
        samples[^2].Should().Be(samples[^1]);
        float peak = 0;
        foreach (float sample in samples) { peak = Math.Max(peak, sample); }
        peak.Should().BeInRange(0.3f, 0.4f, "half of one of 34 services, 94 times the speaker's quarter");
    }

    /// <summary>
    ///  Its Reset System command resets the machine, which keeps its RAM.
    /// </summary>
    [TestMethod]
    public void TheMicrocontrollerResetsTheMachine()
    {
        Apple2gsMachine machine = Machine();
        Write(machine, 0x00_1234, 0x56);
        Write(machine, 0xC041, 0x18);
        Write(machine, AdbData, 0x10);
        Run(machine, 0.001);
        Read(machine, 0xC041).Should().Be(0);
        Read(machine, 0x00_1234).Should().Be(0x56);
    }

    /// <summary>
    ///  A reset in the middle of a command or an answer leaves the microcontroller ready for a new command.
    /// </summary>
    [TestMethod]
    public void AResetGivesUpACommand()
    {
        Apple2gsMachine machine = Machine();
        Command(machine, 0x06, 0x01).Should().BeEmpty();
        machine.Reset();
        Command(machine, 0x0A).Should().Equal(0x00);
        Write(machine, AdbData, 0x0F);
        Run(machine, 0.001);
        machine.Reset();
        Command(machine, 0x0A).Should().Equal(0x00);
    }

    /// <summary>
    ///  The disk port's registers answer only while the Slot register leaves slot 6 to them [1 ch. 8, Table 8-2].
    /// </summary>
    [TestMethod]
    public void TheDiskPortLeavesSlot6ToACard()
    {
        Apple2gsMachine machine = Machine();
        Write(machine, 0xC02D, 0x40);
        Read(machine, 0xC0E9);
        Write(machine, 0xC0E1, 0);
        machine.Bus.MegaII.Iwm.EnabledDrive.Should().Be(0);
        machine.Bus.MegaII.Iwm.Phases.Should().Be(0);
        Write(machine, 0xC02D, 0x00);
        Read(machine, 0xC0E9);
        Write(machine, 0xC0E1, 0);
        machine.Bus.MegaII.Iwm.EnabledDrive.Should().Be(1);
        machine.Bus.MegaII.Iwm.Phases.Should().Be(1);
    }

    /// <summary>
    ///  The Mega II interrupts at every blanking, and every 16th for the quarter second [2 ch. 8].
    /// </summary>
    /// <param name="enable">The enable's bit in <c>$C041</c>.</param>
    /// <param name="blankings">The blankings between interrupts.</param>
    [TestMethod]
    [DataRow((byte)0x08, 1)]
    [DataRow((byte)0x10, 16)]
    public void TheMegaIIInterruptsAtBlankings(byte enable, int blankings)
    {
        Apple2gsMachine machine = Counting(0xC041, enable, 0xC047);
        Run(machine, 0.6);
        machine.Bus.Clock.Blankings.Should().BeInRange(35, 36);
        Read(machine, 0x10).Should().Be((byte)(machine.Bus.Clock.Blankings / (ulong)blankings));
    }

    /// <summary>
    ///  The Mega II's flags are set whether or not they are enabled, bit 0 tells of any request, and <c>$C047</c>
    ///  clears them.
    /// </summary>
    [TestMethod]
    public void TheMegaIIsFlagsNeedNoEnable()
    {
        Apple2gsMachine machine = Machine();
        Run(machine, 0.3);
        Read(machine, 0xC046).Should().Be(0x38);
        machine.Bus.MegaII.InterruptRequest.Should().BeFalse();
        Write(machine, 0xC041, 0xFF);
        Read(machine, 0xC041).Should().Be(0x18);
        Read(machine, 0xC046).Should().Be(0x39);
        Write(machine, 0xC047, 0);
        Read(machine, 0xC046).Should().Be(0x20);
    }

    /// <summary>
    ///  The clock's one-second signal sets its bit in <c>$C023</c>, interrupts while enabled, and is cleared by a 0
    ///  in <c>$C032</c> [1 ch. 4, Tables 4-1 and 4-2].
    /// </summary>
    [TestMethod]
    public void TheClockInterruptsEverySecond()
    {
        Apple2gsMachine machine = Counting(0xC023, 0x04, 0xC032);
        Run(machine, 2.1);
        Read(machine, 0x10).Should().Be(2);
        machine.Bus.MegaII.Vgc.RealTimeClock.Seconds.Should().Be(2);

        Vgc vgc = new();
        vgc.Second();
        vgc.Interrupts.Should().Be(0x40);
        vgc.Write(0xC023, 0xFF);
        vgc.Interrupts.Should().Be(0xC6);
        vgc.Write(0xC032, 0x40);
        vgc.Interrupts.Should().Be(0xC6, "a 1 keeps the bit");
        vgc.Write(0xC032, 0x00);
        vgc.Interrupts.Should().Be(0x06);
    }

    /// <summary>
    ///  Bytes pass to and from the clock chip through <c>$C033</c> and <c>$C034</c>, whose low four bits are the
    ///  border's color [1 ch. 7, Table 7-16]; bit 5 keeps the chip enabled after a byte [2 App. E].
    /// </summary>
    [TestMethod]
    public void TheClocksBytesPassThroughTheVgc()
    {
        Vgc vgc = new();

        // Write the first byte of the seconds, then read it back: write is $01, read $81.
        Send(0x01, last: false);
        Send(0x5A, last: true);
        vgc.RealTimeClock.Seconds.Should().Be(0x5A);
        Send(0x81, last: false);
        vgc.Write(0xC034, 0xE6);
        vgc.Peek(0xC033).Should().Be(0x5A);
        vgc.Peek(0xC034).Should().Be(0x66, "the transfer is over");
        vgc.BorderColor.Should().Be(6);

        // A last byte sent with bit 5 clear is taken before the chip is disabled.
        vgc.Write(0xC034, 0x06);
        Send(0x05, last: false);
        vgc.Write(0xC033, 0x01);
        vgc.Write(0xC034, 0x86);
        vgc.RealTimeClock.Seconds.Should().Be(0x15A);
        vgc.RealTimeClock.Enabled.Should().BeFalse();

        void Send(byte value, bool last)
        {
            vgc.Write(0xC033, value);
            vgc.Write(0xC034, 0xA6);
            if (last) { vgc.Write(0xC034, 0x06); }
        }
    }

    /// <summary>
    ///  The colors read back where the registers have them, and <c>$C021</c> is write only [1 ch. 4].
    /// </summary>
    [TestMethod]
    public void TheVgcKeepsTheColors()
    {
        Apple2gsMachine machine = Machine();
        Write(machine, 0xC022, 0xF6);
        Write(machine, 0xC034, 0x06);
        Write(machine, 0xC021, 0x80);
        Read(machine, 0xC022).Should().Be(0xF6);
        Read(machine, 0xC034).Should().Be(0x06);
        machine.Bus.MegaII.Vgc.Monochrome.Should().BeTrue();
        Write(machine, 0xC031, 0xFF);
        Read(machine, 0xC031).Should().Be(0xC0);
    }

    /// <summary>
    ///  The serial controller's channel A is port 1, at <c>$C039</c> and <c>$C03B</c>, and channel B port 2, at
    ///  <c>$C038</c> and <c>$C03A</c> [1 ch. 7]: each sends at the rate of the 3.6864 MHz crystal [6, sheet 4] and
    ///  interrupts for what it receives.
    /// </summary>
    /// <param name="control">The port's control register.</param>
    /// <param name="data">The port's data register.</param>
    [TestMethod]
    [DataRow(0xC039u, 0xC03Bu)]
    [DataRow(0xC038u, 0xC03Au)]
    public void ThePortsSendAndReceive(uint control, uint data)
    {
        Apple2gsMachine machine = Machine();
        MegaII megaII = machine.Bus.MegaII;
        bool isPrinter = control == 0xC039;
        SccSerialPort port = isPrinter ? megaII.PrinterPort : megaII.ModemPort;
        SccSerialPort other = isPrinter ? megaII.ModemPort : megaII.PrinterPort;

        // 9600 bits a second, 8 bits and a stop bit, each received character interrupting.
        byte[] setup = [4, 0x44, 11, 0xD0, 12, 10, 13, 0, 14, 1, 3, 0xC1, 5, 0x68, 1, 0x10, 9, 0x08];
        foreach (byte value in setup) { Write(machine, control, value); }
        port.CyclesPerCharacter.Should().Be(14_915);

        Write(machine, data, (byte)'A');
        Run(machine, 0.0009);
        port.Device.Held.ToArray().Should().BeEmpty("a character takes 1.04 ms");
        Run(machine, 0.0003);
        port.Device.Held.ToArray().Should().Equal((byte)'A');
        other.Device.Held.ToArray().Should().BeEmpty();

        megaII.InterruptRequest.Should().BeFalse();
        port.Sender.Send("B"u8);
        Run(machine, 0.0001);
        megaII.InterruptRequest.Should().BeTrue();
        machine.Bus.Peek(data);
        megaII.InterruptRequest.Should().BeTrue("a look has no effect");
        Read(machine, data).Should().Be((byte)'B');
        megaII.InterruptRequest.Should().BeFalse();

        port.Sender.Send("C"u8);
        Run(machine, 0.002);
        megaII.InterruptRequest.Should().BeTrue();
        megaII.Reset();
        megaII.InterruptRequest.Should().BeFalse();
        megaII.Scc.MasterInterruptControl.Should().Be(0xC0, "the reset turns interrupts off");
    }
}
