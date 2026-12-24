// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Alto;
using Retrocore.Machines;
using Retrocore.Machines.Alto;

namespace Retrocore.Tests;

/// <summary>
///  The Alto as an <see cref="IMachine"/>: memory as big-endian bytes, the picture, typing and reset.
/// </summary>
[TestClass]
public class AltoHostingTests
{
    /// <summary>
    ///  Word w is at byte addresses 2w (its high byte) and 2w + 1, in the emulator's bank; the I/O page reads its
    ///  registers and can't be poked.
    /// </summary>
    [TestMethod]
    public void MemoryIsBigEndianBytes()
    {
        AltoMachine alto = new();
        IMachine machine = alto;
        IMemoryInspection inspection = alto;
        alto.Memory.Bank(0)[0x1234] = 0xABCD;

        machine.Peek(0x2468).Should().Be(0xAB);
        machine.Peek(0x2469).Should().Be(0xCD);
        inspection.Poke(0x2469, 0x01);
        alto.Memory.Bank(0)[0x1234].Should().Be(0xAB01);

        machine.MemoryAreas[machine.MemoryArea(0x2468)].Should().Be(nameof(AltoMemoryArea.Ram));
        uint keyboard = (uint)AltoKeyboard.Address * 2;
        inspection.ReadArea(keyboard).Should().Be(AltoMemoryArea.Io);
        inspection.CanPoke(keyboard).Should().BeFalse();
        inspection.Invoking(i => i.Poke(keyboard, 0)).Should().Throw<ArgumentException>();
        machine.Peek(keyboard).Should().Be(0xFF, "no key is down");
        alto.Keyboard.Press(AltoKey.Five);
        machine.Peek(keyboard).Should().Be(0x7F, "5 is KBDAD's bit 0");
    }

    /// <summary>
    ///  The picture renders black points black and white ones white, in RGBA.
    /// </summary>
    [TestMethod]
    public void RendersThePicture()
    {
        AltoMachine alto = new();
        IVideoSource video = alto.Display;
        video.Width.Should().Be(606);
        video.Height.Should().Be(808);
        video.CyclesPerFrame.Should().Be(196_000);

        alto.Memory.Bank(0)[0x110] = 0;
        AltoDisplayTests.RunFor(alto, 2 * AltoDisplay.CyclesPerFrame);
        byte[] pixels = new byte[606 * 808 * 4];
        video.Render(pixels, scanned: true);
        int y = 100;
        int x = 300;
        int at = ((y * 606) + x) * 4;
        bool black = alto.Display.IsBlack(x, y);
        pixels.AsSpan(at, 4).ToArray().Should().Equal(black ? [0, 0, 0, 0xFF] : [0xFF, 0xFF, 0xFF, 0xFF]);
    }

    /// <summary>
    ///  A control character holds CTRL before and with its letter's key; Return, Tab and their like have their own keys.
    /// </summary>
    [TestMethod]
    public void TypesControlCharacters()
    {
        AltoMachine alto = new();
        alto.Keyboard.Type('P' - '@').Should().BeTrue();
        alto.Keyboard.Type('\t').Should().BeTrue();
        alto.Keyboard.Type(0).Should().BeFalse();
        alto.Keyboard.Type(0x1C).Should().BeFalse();

        AltoDisplayTests.RunFor(alto, 1);
        alto.Keyboard.IsDown(AltoKey.Control).Should().BeTrue();
        alto.Keyboard.IsDown(AltoKey.P).Should().BeFalse("CTRL goes down first");
        AltoDisplayTests.RunFor(alto, AltoKeyboard.TypingCycles + 1);
        alto.Keyboard.IsDown(AltoKey.Control).Should().BeTrue();
        alto.Keyboard.IsDown(AltoKey.P).Should().BeTrue();
        alto.Keyboard.IsDown(AltoKey.LeftShift).Should().BeFalse();

        AltoDisplayTests.RunFor(alto, (2 * AltoKeyboard.TypingCycles) + 2);
        alto.Keyboard.IsDown(AltoKey.P).Should().BeFalse();
        alto.Keyboard.IsDown(AltoKey.Control).Should().BeFalse();
        alto.Keyboard.IsDown(AltoKey.Tab).Should().BeTrue();
    }

    /// <summary>
    ///  A typed character holds its key down for <see cref="AltoKeyboard.TypingCycles"/> and then lets it go for as
    ///  long; a shifted one has SHIFT down for as long before it, and holds it with the key.
    /// </summary>
    [TestMethod]
    public void TypesCharacters()
    {
        AltoMachine alto = new();
        IKeyboard keyboard = alto;
        keyboard.Type('a').Should().BeTrue();
        keyboard.Type('!').Should().BeTrue();
        keyboard.Type('~').Should().BeFalse("no key types ~");
        alto.Keyboard.Type(0xFFFF).Should().BeFalse();
        alto.Keyboard.Type(-1).Should().BeFalse();
        keyboard.Pending.Should().Be(2);

        AltoDisplayTests.RunFor(alto, 1);
        alto.Keyboard.IsDown(AltoKey.A).Should().BeTrue();
        alto.Keyboard.IsDown(AltoKey.LeftShift).Should().BeFalse();
        AltoDisplayTests.RunFor(alto, AltoKeyboard.TypingCycles + 1);
        alto.Keyboard.IsDown(AltoKey.A).Should().BeFalse();
        keyboard.Pending.Should().Be(1);

        AltoDisplayTests.RunFor(alto, AltoKeyboard.TypingCycles + 1);
        alto.Keyboard.IsDown(AltoKey.LeftShift).Should().BeTrue();
        alto.Keyboard.IsDown(AltoKey.One).Should().BeFalse("SHIFT goes down first");
        keyboard.Pending.Should().Be(1);
        AltoDisplayTests.RunFor(alto, AltoKeyboard.TypingCycles + 1);
        alto.Keyboard.IsDown(AltoKey.One).Should().BeTrue();
        alto.Keyboard.IsDown(AltoKey.LeftShift).Should().BeTrue();
        AltoDisplayTests.RunFor(alto, (2 * AltoKeyboard.TypingCycles) + 2);
        alto.Keyboard.IsDown(AltoKey.One).Should().BeFalse();
        alto.Keyboard.IsDown(AltoKey.LeftShift).Should().BeFalse();
        keyboard.Pending.Should().Be(0);

        keyboard.Type('\n').Should().BeTrue();
        keyboard.Type('\r').Should().BeTrue();
        AltoDisplayTests.RunFor(alto, 1);
        alto.Keyboard.IsDown(AltoKey.LineFeed).Should().BeTrue();
        AltoDisplayTests.RunFor(alto, (2 * AltoKeyboard.TypingCycles) + 2);
        alto.Keyboard.IsDown(AltoKey.Return).Should().BeTrue();
    }

    /// <summary>
    ///  Typing through <see cref="IKeyboard"/> reaches the Executive: "keytest" and Return start KeyTest, which then
    ///  inverts the Q key's cap while Q is down (with <c>RETROCORE_ALTO_MEDIA</c>).
    /// </summary>
    [TestMethod]
    public void TypingRunsAProgram()
    {
        AltoMachine alto = AltoDiagnosticsTests.BootDiagnostics();
        IKeyboard keyboard = alto;
        foreach (char c in "keytest\r")
        {
            keyboard.Type(c).Should().BeTrue();
        }

        AltoDisplayTests.RunFor(alto, 60_000_000);
        keyboard.Pending.Should().Be(0);
        AltoDiagnosticsTests.WhileDown(alto, down => Set(alto, down)).Should().Be((142, 494, 162, 510));
    }

    /// <summary>
    ///  A warm reset boots the machine: the emulator task is back at microinstruction 0, and the clock counts 170 ns
    ///  cycles. An instruction step ends when a microinstruction has run.
    /// </summary>
    [TestMethod]
    public void ResetsAndCounts()
    {
        AltoMachine alto = new();
        IMachineLifecycle lifecycle = alto;
        IMachineClock clock = alto;
        lifecycle.AtResetEntry.Should().BeTrue();
        AltoDisplayTests.RunFor(alto, 1000);
        clock.Ticks.Should().Be(1000);
        clock.TicksPerSecond.Hertz.Should().BeApproximately(5_882_352.94, 0.01);
        lifecycle.AtResetEntry.Should().BeFalse();
        lifecycle.Reset(ResetKind.Warm);
        lifecycle.AtResetEntry.Should().BeTrue();
        ((IMachine)alto).Id.Should().Be("alto-ii");

        // An instruction step runs on through the cycles a microinstruction waits on the memory.
        AltoDisplayTests.RunFor(alto, 60_000);
        ulong start = clock.Ticks;
        ulong total = 0;
        bool waited = false;
        for (int i = 0; i < 10_000; i++)
        {
            ProcessorExecutionResult result = ((IMachine)alto).StepInstruction(100);
            result.Stop.Should().Be(StepStop.InstructionRetired);
            alto.Engine.Suspended.Should().BeFalse();
            total += result.Cycles;
            waited |= result.Cycles > 1;
        }

        total.Should().Be(clock.Ticks - start);
        waited.Should().BeTrue("some microinstructions wait on the memory");

        ((IMachine)alto).Cpu.InstructionSet.Should().BeSameAs(AltoMicrocodeIsa.InstructionSet);
    }

    private static void Set(AltoMachine alto, bool down)
    {
        if (down)
        {
            alto.Keyboard.Press(AltoKey.Q);
        }
        else
        {
            alto.Keyboard.Release(AltoKey.Q);
        }
    }
}
