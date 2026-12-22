// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M68000;
using Retrocore.Machines;
using Retrocore.Machines.Macintosh;

namespace Retrocore.Tests;

/// <summary>
///  The Macintosh as a machine the debugger and front ends drive (<see cref="IMachine"/>), with a synthetic ROM, and
///  its keyboard, mouse and sound as Apple's ROM uses them.
/// </summary>
[TestClass]
public class MacintoshMachineInterfaceTests
{
    // Where the ROM keeps the keys that are down (a bit for each code, as Inside Macintosh I's table of KeyMap elements
    // numbers them), the keyboard's answer to Model Number, the button and the pointer's vertical and horizontal
    // position: found by watching memory as each changed.
    private const int KeyMap = 0x174;
    private const int KeyboardType = 0x21E;
    private const int KeyLast = 0x184;
    private const int MouseButtonState = 0x172;
    private const int Mouse = 0x830;

    /// <summary>
    ///  A step's bus cycle names the bytes it moved, the clock counts the 68000's clocks, and a reset returns to the
    ///  ROM's entry with nothing pressed.
    /// </summary>
    [TestMethod]
    public void MachineRunsAndResets()
    {
        MacintoshMachine machine = Create();
        IMachine generic = machine;
        generic.Id.Should().Be("mac128k");
        generic.Devices.Select(device => device.Id).Should().Equal("disk1", "serialA", "serialB");
        machine.StepInstruction().Stop.Should().Be(StepStop.ResetCompleted);
        ((IMachineLifecycle)machine).AtResetEntry.Should().BeTrue();
        ((IMachineClock)machine).Ticks.Should().Be(machine.Clock);

        ulong start = machine.Clock;
        machine.Run(1000);
        machine.Clock.Should().BeInRange(start + 1000, start + 1020);
        ((IMachineLifecycle)machine).AtResetEntry.Should().BeFalse();

        ProcessorCycle Write(M68000DataStrobes strobes)
        {
            machine.Bus.Write(0x60_0100, new M68000BusAccess(M68000FunctionCode.SupervisorData, strobes), 0x1234);
            return generic.LastCycle;
        }

        ProcessorCycle word = Write(M68000DataStrobes.Word);
        (word.Address, word.Value, word.IsWord).Should().Be((0x60_0100u, (ushort)0x1234, true));
        ProcessorCycle odd = Write(M68000DataStrobes.Lower);
        (odd.Address, odd.Value, odd.IsWord).Should().Be((0x60_0101u, (ushort)0x34, false));
        odd.Operation.Should().Be(BusOperation.Write);

        generic.QueueKey((byte)'a');
        ((IKeyboard)machine).Pending.Should().Be(1);
        machine.Bus.Mouse.Move(5, 5);
        ((IMachineLifecycle)machine).Reset(ResetKind.Warm);
        ((IKeyboard)machine).Pending.Should().Be(0);
        machine.Bus.Mouse.PendingRight.Should().Be(0);
        machine.StepInstruction().Stop.Should().Be(StepStop.ResetCompleted);
    }

    /// <summary>
    ///  Memory's areas and kinds, and writes to it from a debugger, which only main memory takes.
    /// </summary>
    [TestMethod]
    public void MemoryIsInspected()
    {
        MacintoshMachine machine = Create();
        IMemoryInspection memory = machine;
        memory.ReadArea(0).Should().Be(MacMemoryArea.Rom);
        memory.KindAt(0).Should().Be(MemoryKind.Rom);
        memory.KindAt(0x60_0000).Should().Be(MemoryKind.Ram);
        memory.KindAt(0xEF_E1FE).Should().Be(MemoryKind.Io);
        memory.KindAt(0x50_0000).Should().Be(MemoryKind.None);
        memory.CanPoke(0x60_0001).Should().BeTrue();
        memory.Poke(0x60_0001, 0x5A);
        machine.Peek(0x60_0001).Should().Be(0x5A);
        memory.CanPoke(0).Should().BeFalse();
        Action poke = () => memory.Poke(0, 1);
        poke.Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  Apple's ROM beeps, reads the keyboard's model as MAME's does with Apple's keyboard firmware, and keeps the keys
    ///  that are down, the button and the pointer's position in low memory.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void RomReadsTheKeyboardAndTheMouse()
    {
        MacintoshMachine machine = MacRoms.LoadMachineOrSkip(MacModel.Mac128K);
        CollectingAudioSink sink = new();
        machine.Bus.Audio.Sink = sink;
        machine.RunTo(MacintoshMachine.ClocksPerSecond / 2);
        machine.Bus.Audio.Flush();
        Rises(sink.Samples[(2 * machine.Bus.Audio.SampleRate / 10)..]).Should().BeInRange(239, 242, "a 602 Hz beep");
        machine.Bus.Audio.Sink = null;

        machine.RunTo(4 * MacintoshMachine.ClocksPerSecond);
        Span<byte> ram = machine.Bus.Ram;
        ram[KeyboardType].Should().Be(0x03);

        // A key's bit is its code's: the byte it sends over 2.
        foreach (MacKey key in (MacKey[])[MacKey.A, MacKey.Space, MacKey.Y, MacKey.Shift])
        {
            machine.Bus.Keyboard.Press(key);
            RunTenth(machine);
            int code = (int)key >> 1;
            byte[] expected = new byte[16];
            expected[code >> 3] = (byte)(1 << (code & 7));
            machine.Bus.Ram.Slice(KeyMap, 16).ToArray().Should().Equal(expected, $"{key} is down");
            machine.Bus.Keyboard.Release(key);
            RunTenth(machine);
            machine.Bus.Ram.Slice(KeyMap, 16).ToArray().Should().OnlyContain(value => value == 0);
        }

        machine.Bus.Keyboard.HasKeypad = true;
        machine.Bus.Keyboard.Press(MacKey.Keypad5);
        RunTenth(machine);
        machine.Bus.Ram[KeyMap + 10].Should().Be(0x80, "the keypad's 5 is element 87");

        (machine.Bus.Ram[MouseButtonState] & 0x80).Should().NotBe(0);
        machine.Bus.Mouse.ButtonPressed = true;
        RunTenth(machine);
        (machine.Bus.Ram[MouseButtonState] & 0x80).Should().Be(0, "the button is down");

        (int vertical, int horizontal) = Pointer(machine);
        machine.Bus.Mouse.Move(50, 0);
        RunTenth(machine);
        (int newVertical, int newHorizontal) = Pointer(machine);
        newVertical.Should().Be(vertical);
        newHorizontal.Should().BeGreaterThanOrEqualTo(horizontal + 50);
        machine.Bus.Mouse.Move(0, 40);
        RunTenth(machine);
        Pointer(machine).Vertical.Should().BeGreaterThanOrEqualTo(vertical + 40);
        machine.Bus.Mouse.Move(-20, -10);
        RunTenth(machine);
        Pointer(machine).Horizontal.Should().BeLessThanOrEqualTo(newHorizontal - 20);
    }

    /// <summary>
    ///  Apple's Plus ROM takes the keyboard's model, and with System 6.0.8 the arrow keys give the characters they are
    ///  typed by, and the keypad's keys their symbols.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void PlusRomTakesItsKeyboard()
    {
        MacintoshMachine machine = MacRoms.LoadMachineOrSkip(MacModel.MacPlus);
        machine.Bus.Drives.Internal.Insert(MacRoms.LoadDiskOrSkip("system-6.0.8-utilities-1.img"));
        machine.RunTo(45 * MacintoshMachine.ClocksPerSecond);
        machine.Bus.Ram[KeyboardType].Should().Be(0x0B);
        (MacKey Key, char Character)[] keys =
        [
            (MacKey.KeypadLeft, '\x1C'), (MacKey.KeypadRight, '\x1D'), (MacKey.KeypadUp, '\x1E'),
            (MacKey.KeypadDown, '\x1F'), (MacKey.KeypadPlus, '+'), (MacKey.KeypadMultiply, '*'),
            (MacKey.KeypadDivide, '/'), (MacKey.KeypadEquals, '='), (MacKey.Keypad5, '5'), (MacKey.A, 'a')
        ];

        foreach ((MacKey key, char character) in keys)
        {
            machine.Bus.Keyboard.Press(key);
            RunTenth(machine);
            ((char)machine.Bus.Ram[KeyLast + 1]).Should().Be(character, $"{key} types it");
            machine.Bus.Keyboard.Release(key);
            RunTenth(machine);
            machine.Bus.Ram.Slice(KeyMap, 16).ToArray().Should().OnlyContain(value => value == 0);
        }
    }

    private static void RunTenth(MacintoshMachine machine) => machine.Run(MacintoshMachine.ClocksPerSecond / 10);

    private static (int Vertical, int Horizontal) Pointer(MacintoshMachine machine)
    {
        Span<byte> point = machine.Bus.Ram.Slice(Mouse, 4);
        return ((point[0] << 8) | point[1], (point[2] << 8) | point[3]);
    }

    private static int Rises(ReadOnlySpan<float> samples)
    {
        int rises = 0;
        for (int i = 0; i + 2 < samples.Length; i += 2)
        {
            if (samples[i] < 0 && samples[i + 2] >= 0) { rises++; }
        }

        return rises;
    }

    private static MacintoshMachine Create() => new(MacModel.Mac128K, ClassicMacBusTests.Rom("""
                    .cpu M68000
                    .org 0
                    .dbyt $0060, $8000
                    .dbyt $0040, Start
            Start:  MOVEQ #1,D0
            Done:   BRA Done
            """));
}
