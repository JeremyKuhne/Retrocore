// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M68000;
using Retrocore.Machines;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Lisa;
using Retrocore.Media;

namespace Retrocore.Tests;

/// <summary>
///  The Lisa as a machine the debugger and front ends drive (<see cref="IMachine"/>): steps to boundaries, its clock,
///  its resets, its memory as the 68000 sees it now, and typing. A synthetic boot ROM runs, and COP firmware that turns
///  the power on at once.
/// </summary>
[TestClass]
public class LisaMachineInterfaceTests
{
    // The reset vector's program counter: Start, in the boot ROM's special I/O segment.
    private const uint Entry = 0xFE_0010;

    /// <summary>
    ///  The first step to a boundary runs while the power comes on and ends with the reset exception, at the reset
    ///  vector's entry; the next runs an instruction, whose last cycle is the prefetch of the one after.
    /// </summary>
    [TestMethod]
    public void StepsRunTheResetThenInstructions()
    {
        string program = """
                    MOVEQ #1,D0
                    NOP
            Done:   BRA Done
            """;

        LisaMachine machine = Create(program);
        ((IMachineLifecycle)machine).AtResetEntry.Should().BeFalse("the power is off");

        ProcessorExecutionResult result = ((IMachine)machine).StepInstruction(LisaMachine.DefaultInstructionClocks);
        result.Stop.Should().Be(StepStop.ResetCompleted);
        result.Cycles.Should().Be(machine.Clock);
        machine.Processor.Registers.ProgramCounter.Should().Be(Entry);
        ((IMachineLifecycle)machine).AtResetEntry.Should().BeTrue();

        ulong before = machine.Clock;
        result = ((IMachine)machine).StepInstruction(LisaMachine.DefaultInstructionClocks);
        result.Stop.Should().Be(StepStop.InstructionRetired);
        result.Cycles.Should().Be(machine.Clock - before);
        result.Cycles.Should().Be(4, "MOVEQ is one prefetch, already aligned to the memory cycles");
        machine.Processor.Registers.D0.Should().Be(1);
        ((IMachineLifecycle)machine).AtResetEntry.Should().BeFalse();

        ProcessorCycle cycle = ((IMachine)machine).LastCycle;
        cycle.Operation.Should().Be(BusOperation.Read);
        cycle.IsOpcodeFetch.Should().BeTrue();
        cycle.Address.Should().BeInRange(Entry, Entry + 8);
        ((IMachineClock)machine).Ticks.Should().Be(machine.Clock);
    }

    /// <summary>
    ///  The last cycle names what the 68000's cycle moved: a word at its even address, or the byte its data strobe
    ///  selects at that byte's own address, as data breakpoints match them.
    /// </summary>
    [TestMethod]
    public void LastCycleNamesTheBytesMoved()
    {
        LisaMachine machine = Create("Done: BRA Done");
        ProcessorCycle Write(M68000DataStrobes strobes)
        {
            machine.Bus.Write(0xFC_C000, new M68000BusAccess(M68000FunctionCode.SupervisorData, strobes), 0x1234);
            return ((IMachine)machine).LastCycle;
        }

        ProcessorCycle word = Write(M68000DataStrobes.Word);
        (word.Address, word.Value, word.IsWord).Should().Be((0xFC_C000u, (ushort)0x1234, true));
        ProcessorCycle upper = Write(M68000DataStrobes.Upper);
        (upper.Address, upper.Value, upper.IsWord).Should().Be((0xFC_C000u, (ushort)0x12, false));
        ProcessorCycle lower = Write(M68000DataStrobes.Lower);
        (lower.Address, lower.Value, lower.IsWord).Should().Be((0xFC_C001u, (ushort)0x34, false));
        lower.Operation.Should().Be(BusOperation.Write);
    }

    /// <summary>
    ///  The machine's devices are its floppy drive and the ProFile on its parallel port, both offering to save their
    ///  DiskCopy or raw images, and its two serial ports; the ProFile's slot shows its blocks' changes.
    /// </summary>
    [TestMethod]
    public void DevicesAreTheDisksAndTheSerialPorts()
    {
        LisaMachine machine = Create("Done: BRA Done");
        IReadOnlyList<IDevice> devices = ((IMachine)machine).Devices;
        LisaBus bus = machine.Bus;
        IDevice[] expected = [bus.Floppy.Drive, bus.ProFile.Drive, bus.SerialA.Device, bus.SerialB.Device];
        devices.Should().Equal(expected);
        devices.Select(device => device.Id).Should().Equal("floppy", "profile", "serialA", "serialB");
        devices[0].Kind.Should().Be(DeviceKind.FloppyDrive);
        devices[1].Kind.Should().Be(DeviceKind.BlockStorage);
        devices[2].Kind.Should().Be(DeviceKind.SerialPort);
        devices[3].Kind.Should().Be(DeviceKind.SerialPort);
        IDevice[] disks = [devices[0], devices[1]];
        devices[0].Info.Formats.Should().Equal("image", "dc42", "a2r", "scp", "raw");
        devices[1].Info.Formats.Should().Equal("image", "dc42");
        disks.Should().AllSatisfy(device => device.Info.SaveFormats.Should().Equal("image", "dc42"));
        disks.Should().AllSatisfy(device => device.Info.Operations.HasFlag(MediaOperations.Save).Should().BeTrue());

        TaggedBlockDevice profile = new(blockCount: 16, tagSize: ProFileImage.TagSize);
        machine.Bus.ProFile.Drive.Insert(profile, "profile.dc42", "DC42");
        ((IMediumSlot)devices[1]).Medium.Should().BeSameAs(profile);
        devices[1].Media.Should().Be(new MediaState("profile.dc42", "DC42", WriteProtected: false, Changed: false));
        profile.WriteTags(0, new byte[ProFileImage.TagSize]);
        devices[1].Media.Should().Be(new MediaState("profile.dc42", "DC42", WriteProtected: false, Changed: true));
        ((IMediumSlot)devices[1]).Saved("profile.dc42", "DC42", whole: true);
        profile.IsDirty.Should().BeFalse();
    }

    /// <summary>
    ///  With the power off, a step to a boundary runs its budget out.
    /// </summary>
    [TestMethod]
    public void StepsRunOutWhileThePowerIsOff()
    {
        LisaMachine machine = new(
            new byte[LisaBus.BootRomSize],
            LisaVideoProms.Synthetic,
            LisaVideoProms.IdleCop,
            LisaVideoProms.IdleFloppy,
            LisaVideoProms.IdleFloppyState);

        ProcessorExecutionResult result = machine.StepInstruction(500);
        result.Stop.Should().Be(StepStop.BudgetExhausted);
        result.Cycles.Should().BeGreaterThanOrEqualTo(500).And.BeLessThan(530, "a COP cycle is about 21 clocks");
    }

    /// <summary>
    ///  Run counts the 68000's clocks, stopping at the first step that reaches them.
    /// </summary>
    [TestMethod]
    public void RunCountsClocks()
    {
        LisaMachine machine = Create("Done: BRA Done");
        machine.Run(1000);
        machine.Clock.Should().BeInRange(1000, 1015);
    }

    /// <summary>
    ///  A <c>STOP</c> that nothing ends leaves the 68000 waiting, and a step from there runs one step and reports it
    ///  still waiting.
    /// </summary>
    [TestMethod]
    public void StopWaits()
    {
        string program = """
                    STOP #$2700
            Done:   BRA Done
            """;

        LisaMachine machine = Create(program);
        machine.StepInstruction().Stop.Should().Be(StepStop.ResetCompleted);
        machine.StepInstruction().Stop.Should().Be(StepStop.Waiting);
        ProcessorExecutionResult result = machine.StepInstruction();
        result.Stop.Should().Be(StepStop.Waiting);
        result.Cycles.Should().Be(4);
    }

    /// <summary>
    ///  The reset switch, and a double bus fault, reset the system: the next step to a boundary ends with the reset
    ///  exception, at the reset vector's entry.
    /// </summary>
    [TestMethod]
    public void ResetsReachTheResetEntry()
    {
        // The address error vector (3) is odd, so a jump to an odd address faults again taking it.
        string program = """
                    MOVEQ #1,D0
                    JMP [$000001].L
            """;

        LisaMachine machine = Create(program, addressErrorVector: 0x0000_0001);
        machine.StepInstruction().Stop.Should().Be(StepStop.ResetCompleted);
        machine.StepInstruction().Stop.Should().Be(StepStop.InstructionRetired);

        ((IMachineLifecycle)machine).Supported.Should().Be(ResetKind.Warm);
        ((IMachineLifecycle)machine).Reset(ResetKind.Warm);
        machine.StepInstruction().Stop.Should().Be(StepStop.ResetCompleted);
        ((IMachineLifecycle)machine).AtResetEntry.Should().BeTrue();

        machine.StepInstruction().Stop.Should().Be(StepStop.InstructionRetired);

        // The JMP's address error faults again, which halts the 68000 and resets the system.
        machine.StepInstruction().Stop.Should().Be(StepStop.ResetCompleted);
        ((IMachineLifecycle)machine).AtResetEntry.Should().BeTrue();
    }

    /// <summary>
    ///  Memory is read and written as the 68000 sees it now: in setup mode, the boot ROM at addresses with bits 14-16
    ///  clear; with the MMU set up, main memory, which the debugger can write, a read-only segment's too.
    /// </summary>
    [TestMethod]
    public void MemoryIsAsThe68000SeesIt()
    {
        LisaMachine machine = Create("Done: BRA Done");
        machine.StepInstruction();
        IMemoryInspection memory = machine;

        ((IMachine)machine).Peek(Entry).Should().Be(0x60, "BRA's opcode");
        ((IMachine)machine).MemoryAreas[((IMachine)machine).MemoryArea(Entry)].Should().Be(nameof(LisaMemoryArea.Rom));
        ((IMachine)machine).AreaKind(((IMachine)machine).MemoryArea(Entry)).Should().Be(MemoryKind.Rom);
        memory.CanPoke(Entry).Should().BeFalse();
        Action poke = () => memory.Poke(Entry, 0);
        poke.Should().Throw<ArgumentException>();

        // Segment 0: read/write memory at physical $10000; segment 1: read-only memory.
        machine.Bus.Mmu.WriteOrigin(0, 0x080);
        machine.Bus.Mmu.WriteLimit(0, 0x700);
        machine.Bus.Mmu.WriteOrigin(1, 0x000);
        machine.Bus.Mmu.WriteLimit(1, 0x500);
        machine.Bus.Mmu.IsSetup = false;

        memory.CanPoke(0x0010).Should().BeTrue();
        memory.Poke(0x0010, 0xA5);
        machine.Bus.Ram[0x1_0010].Should().Be(0xA5);
        ((IMachine)machine).Peek(0x0010).Should().Be(0xA5);
        memory.KindAt(0x0010).Should().Be(MemoryKind.Ram);
        memory.ReadArea(0x0010).Should().Be(LisaMemoryArea.Ram);

        memory.ReadArea(0x2_0010).Should().Be(LisaMemoryArea.Ram);
        memory.WriteArea(0x2_0010).Should().Be(LisaMemoryArea.None);
        memory.CanPoke(0x2_0010).Should().BeTrue("the 68000 reads memory there");
        memory.Poke(0x2_0010, 0x5A);
        machine.Bus.Ram[0x10].Should().Be(0x5A);
        memory.KindOf(LisaMemoryArea.FloppyRam).Should().Be(MemoryKind.Ram);
        memory.KindOf(LisaMemoryArea.Devices).Should().Be(MemoryKind.Io);
        memory.KindOf(ResetKind.Warm).Should().Be(MemoryKind.None);
    }

    /// <summary>
    ///  Typing holds each key down for <see cref="LisaKeyboard.HoldClocks"/>, then leaves it up as long before the
    ///  next; a capital holds Shift down from that long before its key.
    /// </summary>
    [TestMethod]
    public void TypingPressesKeysInTime()
    {
        LisaMachine machine = Create("Done: BRA Done");
        IKeyboard keyboard = machine;
        const ulong Hold = LisaKeyboard.HoldClocks;
        keyboard.MaximumCode.Should().Be(0x7F);
        keyboard.Type('A').Should().BeTrue();
        keyboard.Type('b').Should().BeTrue();
        keyboard.Type(0x01).Should().BeFalse("the Lisa has no control key");
        keyboard.Pending.Should().Be(2);

        machine.Step();
        machine.Keyboard.IsDown(LisaKey.Shift).Should().BeTrue();
        machine.Keyboard.IsDown(LisaKey.A).Should().BeFalse("Shift goes down first");
        keyboard.Pending.Should().Be(2);

        machine.RunTo(Hold + 100);
        machine.Keyboard.IsDown(LisaKey.A).Should().BeTrue();
        machine.Bus.Cops.Keys[0x10].Should().Be(0x7, "A is line $10's bit 3, low while down");

        machine.RunTo((2 * Hold) + 200);
        machine.Keyboard.IsDown(LisaKey.A).Should().BeFalse();
        machine.Keyboard.IsDown(LisaKey.Shift).Should().BeFalse();
        keyboard.Pending.Should().Be(1);

        machine.RunTo((3 * Hold) + 300);
        machine.Keyboard.IsDown(LisaKey.B).Should().BeTrue();
        machine.Keyboard.IsDown(LisaKey.Shift).Should().BeFalse();

        machine.RunTo((5 * Hold) + 500);
        keyboard.Pending.Should().Be(0);
        machine.Keyboard.NextEvent.Should().Be(ulong.MaxValue);
        machine.Bus.Cops.Keys.ToArray().Should().AllBeEquivalentTo((byte)0xF);
    }

    /// <summary>
    ///  Typing releases only the keys it pressed: a Shift already held stays down after a capital.
    /// </summary>
    [TestMethod]
    public void TypingLeavesHeldKeysDown()
    {
        LisaMachine machine = Create("Done: BRA Done");
        machine.Keyboard.Press(LisaKey.Shift);
        machine.Keyboard.Type('A');
        machine.RunTo((3 * LisaKeyboard.HoldClocks) + 300);
        machine.Keyboard.Pending.Should().Be(0);
        machine.Keyboard.IsDown(LisaKey.A).Should().BeFalse();
        machine.Keyboard.IsDown(LisaKey.Shift).Should().BeTrue();
    }

    /// <summary>
    ///  Moving the mouse steps each axis through the Gray code once a millisecond, backward for right and down.
    /// </summary>
    [TestMethod]
    public void MouseStepsThroughTheGrayCode()
    {
        LisaMachine machine = Create("Done: BRA Done");
        machine.Mouse.Move(right: 2, down: -1);
        machine.Step();
        machine.Bus.Cops.MouseHorizontal.Should().Be(2, "0 back to 2");
        machine.Bus.Cops.MouseVertical.Should().Be(1, "0 on to 1");

        machine.RunTo(LisaMouse.StepClocks + 100);
        machine.Bus.Cops.MouseHorizontal.Should().Be(3);
        machine.Bus.Cops.MouseVertical.Should().Be(1);
        machine.Mouse.PendingRight.Should().Be(0);
        machine.Mouse.PendingDown.Should().Be(0);

        machine.Mouse.ButtonPressed = true;
        machine.Bus.Cops.MouseButtonPressed.Should().BeTrue();
    }

    /// <summary>
    ///  Each key is at its code's place in the matrix: the line in bits 0-4, the bit in bits 5-6.
    /// </summary>
    /// <param name="key">The key.</param>
    /// <param name="line">The matrix line, as MAME's <c>kNN</c> ports number them.</param>
    /// <param name="bit">The line's bit, as MAME's port bits; <c>\ |</c> is where LisaKey puts it, not MAME.</param>
    [TestMethod]
    [DataRow(LisaKey.E, 0x00, 8)]
    [DataRow(LisaKey.Clear, 0x00, 2)]
    [DataRow(LisaKey.Backslash, 0x02, 4)]
    [DataRow(LisaKey.Keypad0, 0x09, 4)]
    [DataRow(LisaKey.M, 0x18, 4)]
    [DataRow(LisaKey.L, 0x19, 4)]
    [DataRow(LisaKey.Command, 0x1F, 8)]
    public void KeysAreAtTheirCodesPlaces(LisaKey key, int line, int bit)
    {
        LisaMachine machine = Create("Done: BRA Done");
        machine.Keyboard.Press(key);
        machine.Bus.Cops.Keys[line].Should().Be((byte)(0xF & ~bit));
        machine.Keyboard.IsDown(key).Should().BeTrue();
        machine.Keyboard.Release(key);
        machine.Bus.Cops.Keys[line].Should().Be(0xF);
    }

    /// <summary>
    ///  Typing maps characters to the US keyboard's keys, with Shift where it needs it.
    /// </summary>
    /// <param name="code">The character.</param>
    /// <param name="key">The key.</param>
    /// <param name="shift">Whether Shift is held.</param>
    [TestMethod]
    [DataRow('a', LisaKey.A, false)]
    [DataRow('Z', LisaKey.Z, true)]
    [DataRow('1', LisaKey.D1, false)]
    [DataRow('!', LisaKey.D1, true)]
    [DataRow('\\', LisaKey.Backslash, false)]
    [DataRow('|', LisaKey.Backslash, true)]
    [DataRow('~', LisaKey.Grave, true)]
    [DataRow('"', LisaKey.Quote, true)]
    [DataRow(' ', LisaKey.Space, false)]
    [DataRow('\r', LisaKey.Return, false)]
    [DataRow('\t', LisaKey.Tab, false)]
    [DataRow((char)127, LisaKey.Backspace, false)]
    public void TypingMapsCharacters(char code, LisaKey key, bool shift)
    {
        LisaKeyboard.TryMap(code, out LisaKey mapped, out bool shifted).Should().BeTrue();
        mapped.Should().Be(key);
        shifted.Should().Be(shift);
    }

    /// <summary>
    ///  Characters the US keyboard has no key for are refused.
    /// </summary>
    /// <param name="code">The character.</param>
    [TestMethod]
    [DataRow(0)]
    [DataRow(10)]
    [DataRow(27)]
    [DataRow(128)]
    [DataRow(-1)]
    public void TypingRefusesWhatHasNoKey(int code) => LisaKeyboard.TryMap(code, out _, out _).Should().BeFalse();

    private static LisaMachine Create(string program, uint addressErrorVector = 0)
    {
        string source = $"""
                    .cpu M68000
                    .org 0
                    .dbyt $0000, $0800          ; the stack, in special I/O until the MMU is set up
                    .dbyt $00FE, Start
                    .dbyt $0000, $0000
                    .dbyt ${addressErrorVector >> 16:X4}, ${addressErrorVector & 0xFFFF:X4}
            Start:
            {program}
            """;

        // Start is at $10: the reset vector's entry is $FE0010.
        return new(
            LisaBusTests.Rom(source),
            LisaVideoProms.Synthetic,
            LisaVideoProms.PowerOnCop,
            LisaVideoProms.IdleFloppy,
            LisaVideoProms.IdleFloppyState);
    }
}
