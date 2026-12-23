// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Apple2gs;

namespace Retrocore.Tests;

/// <summary>
///  The functions that the Apple IIgs's ROM 03 added to bank <c>$FF</c>: GS/OS's data mover, its calls for the speed and
///  the slots, and the Monitor's commands that go over the end of a bank or run a program a step at a time.
/// </summary>
/// <remarks>
///  <para>
///   The tests are inconclusive without Apple's ROMs and firmware (<see cref="Apple2gsRoms"/>).
///  </para>
/// </remarks>
[TestClass]
public sealed class Apple2gsFunctionTests
{
    // The vectors, in bank $E1, and the place of a program's results.
    private const uint MoveInfo = 0xE1_0200, SetSystemSpeed = 0xE1_0204, SlotArbiter = 0xE1_0208;
    private const int Outcome = 0x2F80;

    // The moves, by the way the source and the destination go for each byte.
    private const int MoveCommand = 0x0800, SourceUp = 1, SourceDown = 2, DestinationUp = 4, DestinationDown = 8;

    /// <summary>
    ///  Each command of the data mover goes on in the next bank or the one before, on both sides, and leaves the caller's
    ///  stack and data bank as they should be.
    /// </summary>
    /// <param name="steps">The way that the addresses go.</param>
    [TestMethod]
    [DataRow(0)]
    [DataRow(SourceUp)]
    [DataRow(SourceDown)]
    [DataRow(DestinationUp)]
    [DataRow(DestinationDown)]
    [DataRow(SourceUp | DestinationUp)]
    [DataRow(SourceDown | DestinationUp)]
    [DataRow(SourceUp | DestinationDown)]
    [DataRow(SourceDown | DestinationDown)]
    public void MoveInfoGoesOverTheBanksEnd(int steps)
    {
        const int Count = 9;
        const uint Source = 0x02_FFFC, Destination = 0x04_FFFA;
        Apple2gsMachine machine = Start();
        for (uint i = 0; i < 32; i++)
        {
            Apple2gsSlotFirmwareTests.Poke(machine, Source - 12 + i, [(byte)(0x40 + i)]);
            Apple2gsSlotFirmwareTests.Poke(machine, Destination - 12 + i, [0xEE]);
        }

        Dictionary<uint, byte> expected = [];
        for (int i = 0; i < Count; i++)
        {
            uint from = (uint)(Source + Step(SourceUp, SourceDown) * i);
            expected[(uint)(Destination + Step(DestinationUp, DestinationDown) * i)] = machine.Bus.Peek(from);
        }

        Move(machine, Source, Destination, Count, MoveCommand | steps).Should().Be((0, false, 0));
        for (uint address = Destination - 12; address < Destination + 20; address++)
        {
            machine.Bus.Peek(address).Should().Be(expected.GetValueOrDefault(address, (byte)0xEE), $"it is at ${address:X6}");
        }

        int Step(int up, int down) => (steps & up) != 0 ? 1 : (steps & down) != 0 ? -1 : 0;
    }

    /// <summary>
    ///  The data mover gives <c>$FFFF</c> with the carry for a command or an address that is not good, and does nothing
    ///  for a count of 0.
    /// </summary>
    [TestMethod]
    public void MoveInfoRefusesWhatItDoesNotKnow()
    {
        const uint Source = 0x02_1000, Destination = 0x02_2000;
        Apple2gsMachine machine = Start();
        Apple2gsSlotFirmwareTests.Poke(machine, Source, [0x55]);

        // Both ways at once, a bit that no command has, and none of the commands' own.
        foreach (int command in (ReadOnlySpan<int>)[MoveCommand | SourceUp | SourceDown, MoveCommand | 0x10, SourceUp])
        {
            Move(machine, Source, Destination, 1, command).Should().Be((0xFFFF, true, 0), $"the command is ${command:X4}");
        }

        Move(machine, 0x0100_0000, Destination, 1, MoveCommand | SourceUp | DestinationUp).Should().Be((0xFFFF, true, 0));
        Move(machine, Source, Destination, 0, MoveCommand | SourceUp | DestinationUp).Should().Be((0, false, 0));
        machine.Bus.Peek(Destination).Should().Be(0);
    }

    /// <summary>
    ///  The speed's call gives the speed of before and sets the new one, or keeps it for 3.
    /// </summary>
    [TestMethod]
    public void SetSystemSpeedGivesTheSpeedOfBefore()
    {
        Apple2gsMachine machine = Start();
        Set(1);
        Set(0).Should().Be((1, false));
        Set(3).Should().Be((0, false));
        Set(2).Should().Be((0, true));
        Set(3).Should().Be((1, true));

        (int Before, bool Fast) Set(byte speed)
        {
            Call(machine, SetSystemSpeed, a: speed, x: 0);
            return (Word(machine, 0), (machine.Bus.Peek(0x00_C036) & 0x80) != 0);
        }
    }

    /// <summary>
    ///  The slot arbiter tells whether a slot has its port or its card, and gives error <c>$10</c> for the other and for
    ///  slot 0.
    /// </summary>
    [TestMethod]
    public void SlotArbiterTellsWhatASlotHas()
    {
        Apple2gsMachine machine = Start();
        int slots = machine.Bus.Peek(0x00_C02D);
        for (int slot = 1; slot < 8; slot++)
        {
            if (slot == 3) { continue; }
            bool hasCard = ((slots >> slot) & 1) != 0;
            Ask(slot).Should().Be(hasCard ? 0x10 : 0, $"it is slot {slot}'s port");
            Ask(slot | 8).Should().Be(hasCard ? 0 : 0x10, $"it is slot {slot}'s card");
        }

        Ask(0).Should().Be(0x10);
        Ask(0x0300).Should().Be(0);

        int Ask(int slot)
        {
            Call(machine, SlotArbiter, a: (ushort)slot, x: 0);
            int inUse = Word(machine, 4);
            (inUse >> 8).Should().Be(slots & 0xFE);
            (inUse & 0xFF).Should().Be(~slots & 0xFE);
            (machine.Bus.Peek(Outcome + 2) & 1).Should().Be(Word(machine, 0) == 0 ? 0 : 1);
            return Word(machine, 0);
        }
    }

    /// <summary>
    ///  The Monitor stores, shows, copies, compares and finds bytes on both sides of a bank's end, but does not find a
    ///  pattern that goes over it.
    /// </summary>
    [TestMethod]
    public void MonitorGoesOverTheBanksEnd()
    {
        byte[] bytes = [0x11, 0x22, 0x33, 0x44, 0x55, 0x66, 0x77, 0x88];
        Apple2gsMachine machine = StartMonitor();
        Command(machine, "2/FFFC:11 22 33 44 55 66 77 88");
        Apple2gsToolCall.Bytes(machine, 0x02_FFFC, 8).Should().Equal(bytes);
        Command(machine, "2/FFFC.3/3").Should().Contain("02/FFFC:11 22 33 44-.\"3D").And.Contain("03/0000:55 66 77 88-Ufw.");

        Command(machine, "4/FFFE<2/FFFC.3/3M");
        Apple2gsToolCall.Bytes(machine, 0x04_FFFE, 8).Should().Equal(bytes);
        Command(machine, "5/2:0");
        Command(machine, "4/FFFE<2/FFFC.3/3V").Should().Contain("03/0000:55 (00)");

        Command(machine, "\\22 33\\<2/FFF0.3/10P").Should().Contain("02/FFFD:");
        Command(machine, "\\66 77\\<2/FFF0.3/10P").Should().Contain("03/0001:");
        Command(machine, "\\44 55\\<2/FFF0.3/10P").Should().NotContain("02/FFFF:");
    }

    /// <summary>
    ///  Step does an instruction for each key, a call too, and shows the registers after it and the next instruction.
    /// </summary>
    [TestMethod]
    public void StepShowsTheRegisters()
    {
        Apple2gsMachine machine = StartMonitor();
        Command(machine, "300:A9 12 AA E8 20 09 03 EA 00 A0 34 60");
        Command(machine, "300S").Should().Contain("Step").And.Contain("LDA #12");
        (string Registers, string Instruction)[] steps =
        [
            ("A=0012 X=0000 Y=0000 S=017F", "TAX"),
            ("A=0012 X=0012 Y=0000 S=017F", "INX"),
            ("A=0012 X=0013 Y=0000 S=017F", "JSR 0309"),
            ("A=0012 X=0013 Y=0000 S=017D", "LDY #34"),
            ("A=0012 X=0013 Y=0034 S=017D", "RTS"),
            ("A=0012 X=0013 Y=0034 S=017F", "NOP")
        ];

        foreach ((string registers, string instruction) in steps)
        {
            machine.Type(" ");
            machine.Run(seconds: 0.5);
            string[] lines = machine.Screen().Split('\n', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries);
            lines[^3].Should().Contain(registers);
            lines[^1].Should().EndWith(instruction);
        }
    }

    /// <summary>
    ///  Step takes a return address in native mode from the wrong page when it goes over a page's end: the pointer's high
    ///  byte stays as it was.
    /// </summary>
    [TestMethod]
    public void StepPullsWithinAPage()
    {
        Apple2gsMachine machine = StartMonitor();

        // The address is $1006, with $20 where the pointer goes back to.
        foreach (string command in (string[])["9FF:6 10", "900:20", "1000:60", "0=e", "9FE=S", "1000S"])
        {
            Command(machine, command);
        }

        machine.Type(" ");
        machine.Run(seconds: 0.5);
        machine.Screen().Should().Contain("S=0900").And.Contain("00/2007:");
    }

    private static Apple2gsMachine Start()
    {
        Apple2gsMachine machine = Apple2gsRoms.LoadMachineOrSkip(Apple2gsRomVersion.Rom03);
        machine.RunUntil("Check startup device!");
        return machine;
    }

    private static Apple2gsMachine StartMonitor()
    {
        Apple2gsMachine machine = Start();
        machine.Reset();
        machine.RunUntil("\n]");
        Command(machine, "CALL-151");
        return machine;
    }

    // Types a command, and gives the screen after it.
    private static string Command(Apple2gsMachine machine, string command)
    {
        machine.Type(command + "\r");
        machine.Run(seconds: 1 + 0.1 * command.Length);
        return machine.Screen();
    }

    // Calls the data mover, and gives A, the carry and how far the stack is from where it should be.
    private static (int Result, bool Carry, int StackLeft) Move(
        Apple2gsMachine machine,
        uint source,
        uint destination,
        uint count,
        int command)
    {
        List<byte> pushes = [];
        foreach (uint value in (ReadOnlySpan<uint>)[source, destination, count])
        {
            pushes.AddRange([0xF4, (byte)(value >> 16), (byte)(value >> 24), 0xF4, (byte)value, (byte)(value >> 8)]);
        }

        pushes.AddRange([0xF4, (byte)command, (byte)(command >> 8)]);
        Call(machine, MoveInfo, a: 0, x: 0, [.. pushes]);
        return (Word(machine, 0), (machine.Bus.Peek(Outcome + 2) & 1) != 0, 0x1FFF - Word(machine, 6));
    }

    // Calls a vector in native mode with 16-bit registers, and keeps A, the flags, X and the stack pointer. The call
    // must leave the data bank as it is.
    private static void Call(Apple2gsMachine machine, uint vector, ushort a, ushort x, params ReadOnlySpan<byte> pushes)
    {
        const byte CallersBank = 2;
        Apple2gsSlotFirmwareTests.Run(machine,
        [
            0x18, 0xFB, 0xC2, 0x30, 0xA9, 0xFF, 0x1F, 0x1B,
            0xF4, CallersBank, CallersBank, 0xAB, 0xAB,
            .. pushes,
            0xA9, (byte)a, (byte)(a >> 8), 0xA2, (byte)x, (byte)(x >> 8),
            0x22, (byte)vector, (byte)(vector >> 8), (byte)(vector >> 16),
            0x08, 0xC2, 0x30,
            0x8F, Outcome & 0xFF, Outcome >> 8, 0,
            0x8A, 0x8F, (Outcome + 4) & 0xFF, Outcome >> 8, 0,
            0xE2, 0x20, 0x68, 0x8F, (Outcome + 2) & 0xFF, Outcome >> 8, 0,
            0x8B, 0x68, 0x8F, (Outcome + 3) & 0xFF, Outcome >> 8, 0, 0xC2, 0x20,
            0x3B, 0x8F, (Outcome + 6) & 0xFF, Outcome >> 8, 0,
            0xA9, 0xFF, 0x01, 0x1B, 0x38, 0xFB
        ]);

        machine.Bus.Peek(Outcome + 3).Should().Be(CallersBank);
    }

    private static int Word(Apple2gsMachine machine, uint offset) =>
        machine.Bus.Peek(Outcome + offset) | (machine.Bus.Peek(Outcome + offset + 1) << 8);
}
