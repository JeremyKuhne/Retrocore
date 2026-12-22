// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Ti99;

namespace Retrocore.Tests;

/// <summary>
///  The Speech Synthesizer (<see cref="Ti99SpeechSynthesizer"/>) on the I/O port: SBE reaches the TMS 5220, READY
///  follows the 5220's, and everything else, the expansion box's cycles, passes through.
/// </summary>
[TestClass]
public class Ti99SpeechSynthesizerTests
{
    private const ushort Program = 0x0100;

    // RESET's vector (WP >8300, PC >0100), then the words of a program at >0100.
    private static Ti99Machine Machine(params ushort[] program)
    {
        byte[] rom = new byte[Ti99Bus.RomSize];
        rom[0] = 0x83;
        rom[2] = Program >> 8;
        rom[3] = Program & 0xFF;
        for (int i = 0; i < program.Length; i++)
        {
            rom[Program + (2 * i)] = (byte)(program[i] >> 8);
            rom[Program + (2 * i) + 1] = (byte)program[i];
        }

        return new(new Ti99Roms(rom, new byte[Ti99Roms.ConsoleGroms * Tmc0430.Size]));
    }

    private static ushort Register(Ti99Machine machine, int register) =>
        (ushort)((machine.Console.Bus.Ram[2 * register] << 8) | machine.Console.Bus.Ram[(2 * register) + 1]);

    /// <summary>
    ///  A program loads speech address 0 a nibble at a time at <c>&gt;9400</c>, sends Read Byte and reads the
    ///  vocabulary's first byte at <c>&gt;9000</c>, as the <i>Editor/Assembler</i> manual's check for the
    ///  synthesizer does (§22.1.6); the memory expansion behind the module still answers, and the speech cycles
    ///  waited on READY.
    /// </summary>
    [TestMethod]
    public void AProgramReadsTheVocabularyThroughTheModule()
    {
        Ti99Machine machine = Machine(
            0x0200, 0x4000, // LI   R0,>4000
            0xD800, 0x9400, // MOVB R0,@>9400
            0xD800, 0x9400, // MOVB R0,@>9400
            0xD800, 0x9400, // MOVB R0,@>9400
            0xD800, 0x9400, // MOVB R0,@>9400
            0xD800, 0x9400, // MOVB R0,@>9400
            0x0200, 0x1000, // LI   R0,>1000
            0xD800, 0x9400, // MOVB R0,@>9400
            0xD060, 0x9000, // MOVB @>9000,R1
            0x0203, 0x1234, // LI   R3,>1234
            0xC803, 0xA000, // MOV  R3,@>A000
            0x10FF);        // JMP  $

        byte[] vocabulary = new byte[2 * Ti99SpeechSynthesizer.RomSize];

        // Read Byte gives a ROM's byte reversed.
        vocabulary[0] = 0x55;
        Ti99MemoryExpansion memory = new();
        machine.Attach(new Ti99ExpansionBox(memory));
        Ti99SpeechSynthesizer speech = new(vocabulary);
        machine.AttachSpeech(speech);
        machine.Console.Bus.IoPort.Should().BeSameAs(speech);
        speech.Through.Should().BeSameAs(machine.ExpansionBox);

        // The first step runs RESET's sequence.
        machine.StepInstruction();
        ulong before = machine.Console.Processor.Clocks;
        for (int i = 0; i < 9; i++)
        {
            machine.StepInstruction();
        }

        ulong speechClocks = machine.Console.Processor.Clocks - before;
        machine.StepInstruction();
        machine.StepInstruction();

        Register(machine, 1).Should().Be(0xAA00);
        memory.Ram.Span[0x2000].Should().Be(0x12, "the box behind the module still takes its cycles");
        speechClocks.Should().BeGreaterThan(6 * 57, "each write held READY for at least its 3-tick pulse");
    }

    /// <summary>
    ///  The two speech ROMs are banks 0 and 1, the vocabulary's first and second 16 KB.
    /// </summary>
    [TestMethod]
    public void TheSecondRomIsBankOne()
    {
        byte[] vocabulary = new byte[2 * Ti99SpeechSynthesizer.RomSize];
        vocabulary[0x4001] = 0x5A;
        Ti99SpeechSynthesizer speech = new(vocabulary);
        foreach (byte nibble in new byte[] { 1, 0, 0, 4, 0 })
        {
            speech.WriteSpeech((byte)(0x40 | nibble));
        }

        speech.WriteSpeech(0x10);
        speech.ReadSpeech().Should().Be(0x5A);
    }

    /// <summary>
    ///  READY is held for the 5220's ticks in processor clocks, 18.75 to a tick rounded up, and the 5220 runs on the
    ///  processor's clocks: 3 ticks of a write's pulse are 57 clocks, and the load address's 42 µs pass in 7 ticks.
    /// </summary>
    [TestMethod]
    public void ReadyCountsInProcessorClocks()
    {
        Ti99SpeechSynthesizer speech = new([]);
        speech.WriteSpeech(0x40);
        speech.TakeReadyClocks().Should().Be(57);
        speech.Advance(131);
        speech.WriteSpeech(0x40);
        speech.TakeReadyClocks().Should().Be(75, "6 of its 7 ticks have passed: 1 more, then the pulse");
        // The console clocks the module through the wait too.
        speech.Advance(75 + 131);
        speech.WriteSpeech(0x40);
        speech.TakeReadyClocks().Should().Be(57, "the second load address's 7 ticks have passed");
    }

    /// <summary>
    ///  Two speech accesses in one instruction, before the console takes the wait: the second waits only for what is
    ///  left after the first's own wait, 2 ticks for the read, then 2 and the write's 3, and the instruction's clocks
    ///  run the 5220 through them once. The last access's wait is left for those clocks, so its samples are heard.
    /// </summary>
    [TestMethod]
    public void AnInstructionsAccessesWaitOnce()
    {
        Ti99SpeechSynthesizer speech = new([]);
        speech.ReadSpeech();
        speech.WriteSpeech(0x40);
        speech.TakeReadyClocks().Should().Be(132, "7 ticks are 131.25 clocks");
        speech.Advance(132);
        speech.WriteSpeech(0x40);
        speech.TakeReadyClocks().Should().Be(132, "4 of the load address's 7 ticks are left, then the pulse's 3");

        speech.Advance(132);
        speech.WriteSpeech(0x40);
        speech.Synthesizer.TakeWaitTicks().Should().Be(7, "a lone access leaves its wait to Advance, which plays it");
    }

    /// <summary>
    ///  Memory, CRU, interrupt and audio pass through to what is behind the module, and the module's own audio adds
    ///  to it; with nothing behind, memory and CRU go undriven.
    /// </summary>
    [TestMethod]
    public void OtherCyclesPassThrough()
    {
        Ti99SpeechSynthesizer speech = new([]);
        speech.ReadMemory(0xA000).Should().BeNull();
        speech.ReadCru(0x0880).Should().BeNull();
        speech.Interrupt.Should().BeFalse();

        Ti99RecordingPort port = new() { Interrupt = true, Audio = 0.25f, ReadyClocks = 10 };
        port.Memory[0xA000] = 0x42;
        speech.Through = port;
        speech.ReadMemory(0xA000).Should().Be(0x42);
        speech.ReadCru(0x0880).Should().BeTrue();
        speech.PeekMemory(0xA000).Should().Be(0x42);
        speech.WriteMemory(0xA002, 0x01);
        speech.WriteCru(0x0880, value: true);
        speech.Advance(30);
        port.Cycles.Should().Contain(["W A002 01", "C 880 1"]);
        port.Advanced.Should().Be(30);
        speech.Interrupt.Should().BeTrue();
        speech.TakeReadyClocks().Should().Be(10);
        speech.Audio.Should().Be(0.25f, "the synthesizer at rest adds nothing");
        speech.WriteSpeech(0x10);
        speech.ReadSpeech();
        port.Cycles.Should().NotContain(cycle => cycle.Contains("speech"), "the module takes the speech cycles");
    }

    /// <summary>
    ///  The module goes in front of the box whichever is attached first, and taking either off leaves the other on
    ///  the port; a power-on clears the synthesizer.
    /// </summary>
    [TestMethod]
    public void TheBoxPlugsInBehindTheModule()
    {
        Ti99Machine machine = Machine(0x10FF);
        Ti99SpeechSynthesizer speech = new([]);
        Ti99ExpansionBox box = new(new Ti99MemoryExpansion());
        machine.AttachSpeech(speech);
        machine.Attach(box);
        machine.Console.Bus.IoPort.Should().BeSameAs(speech);
        speech.Through.Should().BeSameAs(box);
        IMemoryInspection memory = machine;
        memory.KindAt(0x9000).Should().Be(MemoryKind.Io);
        memory.KindAt(0x9400).Should().Be(MemoryKind.Io);

        machine.Attach(box: null);
        machine.Console.Bus.IoPort.Should().BeSameAs(speech);
        speech.Through.Should().BeNull();

        machine.Attach(box);
        machine.AttachSpeech(speech: null);
        machine.Console.Bus.IoPort.Should().BeSameAs(box);
        speech.Through.Should().BeNull();
        memory.KindAt(0x9000).Should().Be(MemoryKind.None);

        machine.AttachSpeech(speech);
        speech.WriteSpeech(0x60);
        speech.Synthesizer.IsSpeakingExternal.Should().BeTrue();
        machine.PowerOn();
        speech.Synthesizer.IsSpeakingExternal.Should().BeFalse();
        speech.Synthesizer.Status.Should().Be(Tms5220.BufferLow | Tms5220.BufferEmpty);
    }

    /// <summary>
    ///  The constructor takes up to 32 KB of vocabulary.
    /// </summary>
    [TestMethod]
    public void TheConstructorChecksTheVocabulary()
    {
        Action tooBig = () => _ = new Ti99SpeechSynthesizer(new byte[(2 * Ti99SpeechSynthesizer.RomSize) + 1]);
        tooBig.Should().ThrowExactly<ArgumentException>();
    }
}
