// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Apple2gs;
using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  The Apple IIgs's mouse firmware in slot 4, called from AppleSoft and from machine code, with the ADB mouse moving.
/// </summary>
/// <remarks>
///  <para>
///   The tests are inconclusive without Apple's ROMs and firmware (<see cref="Apple2gsRoms"/>).
///  </para>
/// </remarks>
[TestClass]
public class Apple2gsMouseFirmwareTests
{
    private const uint MouseX = 0x47C, MouseY = 0x4FC, MouseStatus = 0x77C;

    // The calls' places in the table at $C412.
    private const int SetMouse = 0, ReadMouse = 2, ClearMouse = 3, PosMouse = 4, ClampMouse = 5, HomeMouse = 6,
        InitMouse = 7;

    private static Apple2gsMachine Applesoft(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = Apple2gsRoms.LoadMachineOrSkip(version);
        machine.RunUntil("Check startup device!");
        machine.Reset();
        machine.RunUntil("\n]");
        return machine;
    }

    /// <summary>
    ///  BASIC's <c>INPUT</c> from slot 4 gives the position, within 0 to 1023, and the button's number, which is negative
    ///  once a key is pressed.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void BasicReadsTheMouse(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = Applesoft(version);
        AdbMouse mouse = machine.Mouse ?? throw new InvalidOperationException("The firmware is loaded.");
        machine.Type("10 HOME:PR#4:PRINT CHR$(1):PR#0:IN#4\r");
        machine.Type("20 INPUT \"\";X,Y,B:VTAB 9:PRINT \"<\"X\",\"Y\",\"B\"> \":GOTO 20\rRUN\r");
        machine.RunUntil("<0,0,4>", seconds: 20);
        mouse.Move(10, -5);
        machine.RunUntil("<10,0,4>");
        mouse.Move(-3, 20);
        machine.RunUntil("<7,20,4>");
        mouse.Button = true;
        machine.RunUntil("<7,20,1>");
        mouse.Button = false;
        for (int i = 0; i < 30; i++)
        {
            mouse.Move(50, 0);
            machine.Run(seconds: 0.05);
        }

        machine.RunUntil("<1023,20,4>");
        machine.Type("A");
        machine.RunUntil("<1023,20,-4>");
    }

    /// <summary>
    ///  The machine code calls: limits in the wrong order change places, a low one from $80 to $FF turns negative
    ///  instead, and a read adds the movement and says that the mouse moved.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void ProgramsLimitTheMouse(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = Applesoft(version);
        AdbMouse mouse = machine.Mouse ?? throw new InvalidOperationException("The firmware is loaded.");
        Call(machine, InitMouse);
        Call(machine, SetMouse, 1);
        Limit(machine, axis: 0, low: 0x200, high: 0x100);
        Limit(machine, axis: 1, low: 0x00F0, high: 0x0020);
        Call(machine, HomeMouse);
        (Word(machine, MouseX), Word(machine, MouseY)).Should().Be((0x100, 0xFFF0));

        Call(machine, ReadMouse);
        mouse.Move(5, 20);
        machine.Run(seconds: 0.05);
        Call(machine, ReadMouse);
        (Word(machine, MouseX), Word(machine, MouseY)).Should().Be((0x105, 0x0004));
        machine.Bus.Peek(MouseStatus).Should().Be(0x20);
        mouse.Move(0, 60);
        machine.Run(seconds: 0.05);
        Call(machine, ReadMouse);
        (Word(machine, MouseX), Word(machine, MouseY)).Should().Be((0x105, 0x0020));
    }

    /// <summary>
    ///  In a range that goes past $7FFF, a Y position does so, but an X position goes to its low limit when Y's limits
    ///  are both positive: the ROM looks at the signs of Y's limits there. A position outside two positive limits that
    ///  passes 0 goes to the far one.
    /// </summary>
    [TestMethod]
    public void PositionsThatChangeSignTakeTheRomsLimits()
    {
        Apple2gsMachine machine = Applesoft(Apple2gsRomVersion.Rom01);
        AdbMouse mouse = machine.Mouse ?? throw new InvalidOperationException("The firmware is loaded.");
        Call(machine, InitMouse);
        Limit(machine, axis: 0, low: 0x1000, high: 0xF000);
        Read(0x7FF0, 0).Should().Be((0x1000, 0));
        Limit(machine, axis: 1, low: 0x1000, high: 0xF000);
        Read(0x7FF0, 0x7FF0).Should().Be((0x8018, 0x8018));
        Limit(machine, axis: 0, low: 0, high: 1023);
        Read(0xFFFF, 0x7FF0).X.Should().Be(1023);

        (int X, int Y) Read(int x, int y)
        {
            Call(machine, ReadMouse);
            SetWord(machine, MouseX, x);
            SetWord(machine, MouseY, y);
            mouse.Move(0x28, y == 0 ? 0 : 0x28);
            machine.Run(seconds: 0.05);
            Call(machine, ReadMouse);
            return (Word(machine, MouseX), Word(machine, MouseY));
        }
    }

    /// <summary>
    ///  Setting the limits does not move the mouse to the low ones as the Firmware Reference says: ROMs 00 and 01 read
    ///  the mouse, and ROM 03 leaves it. The calls that set the position leave out the movement that waits.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void LimitsReadTheMouseAndPositionsDropItsMovement(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = Applesoft(version);
        AdbMouse mouse = machine.Mouse ?? throw new InvalidOperationException("The firmware is loaded.");
        Call(machine, InitMouse);
        SetWord(machine, MouseX, 200);
        SetWord(machine, MouseY, 100);
        Move();
        Limit(machine, axis: 0, low: 0, high: 500);
        (int X, int Y) moved = version == Apple2gsRomVersion.Rom03 ? (200, 100) : (205, 107);
        (Word(machine, MouseX), Word(machine, MouseY)).Should().Be(moved);

        foreach (int call in (ReadOnlySpan<int>)[PosMouse, ClearMouse])
        {
            Move();
            Call(machine, call);
            (int, int) position = (Word(machine, MouseX), Word(machine, MouseY));
            position.Should().Be(call == PosMouse ? moved : (0, 0));
            Call(machine, ReadMouse);
            (Word(machine, MouseX), Word(machine, MouseY)).Should().Be(position);
        }

        void Move()
        {
            mouse.Move(5, 7);
            machine.Run(seconds: 0.05);
        }
    }

    private static void Limit(Apple2gsMachine machine, byte axis, int low, int high)
    {
        machine.Bus.Poke(0x478, (byte)low);
        machine.Bus.Poke(0x578, (byte)(low >> 8));
        machine.Bus.Poke(0x4F8, (byte)high);
        machine.Bus.Poke(0x5F8, (byte)(high >> 8));
        Call(machine, ClampMouse, axis);
    }

    // Runs LDA #a, LDX #$C4, LDY #$40, JSR to the call and a JMP to itself.
    private static void Call(Apple2gsMachine machine, int call, byte a = 0)
    {
        byte entry = machine.Bus.Peek(0x00_C412 + (uint)call);
        ReadOnlySpan<byte> program = [0xA9, a, 0xA2, 0xC4, 0xA0, 0x40, 0x20, entry, 0xC4, 0x4C, 0x09, 0x03];
        for (int i = 0; i < program.Length; i++) { machine.Bus.Poke(0x300 + (uint)i, program[i]).Should().BeTrue(); }
        while (!machine.Processor.IsInstructionBoundary) { machine.StepCycle(); }
        machine.Processor.Registers = new(
            Accumulator: 0,
            X: 0,
            Y: 0,
            StackPointer: 0x01FF,
            DirectPage: 0,
            DataBank: 0,
            ProgramBank: 0,
            ProgramCounter: 0x0300,
            Status: 0x30,
            Emulation: true);

        for (int i = 0; i < 100_000 && machine.Cpu.ProgramCounter != 0x309; i++) { machine.StepInstruction(); }

        // The bank is 0 too.
        machine.Cpu.ProgramCounter.Should().Be(0x309);
    }

    private static int Word(Apple2gsMachine machine, uint low) =>
        machine.Bus.Peek(low) | machine.Bus.Peek(low + 0x100) << 8;

    private static void SetWord(Apple2gsMachine machine, uint low, int value)
    {
        machine.Bus.Poke(low, (byte)value);
        machine.Bus.Poke(low + 0x100, (byte)(value >> 8));
    }
}
