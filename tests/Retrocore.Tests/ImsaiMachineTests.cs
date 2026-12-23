// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Imsai;
using Retrocore.Machines.S100;

namespace Retrocore.Tests;

/// <summary>
///  The IMSAI 8080 and its front panel, against the General Assembly and Test Instructions of its user manual.
/// </summary>
[TestClass]
public class ImsaiMachineTests
{
    // More CPU cycles than any press takes.
    private const int Press = 100;

    // The status lights, as the 8080's status byte.
    private const byte Fetch = 0xA2;
    private const byte MemoryRead = 0x82;
    private const byte InputRead = 0x42;
    private const byte OutputWrite = 0x10;

    /// <summary>
    ///  The manual's system functional test: stopped at power-on, then after RESET at address 0 with MEMR, M1 and WO
    ///  lit, WAIT on, and RUN off.
    /// </summary>
    [TestMethod]
    public void PowersUpStoppedAtZero()
    {
        ImsaiMachine machine = new(new ImsaiConfiguration());
        machine.Run(Press);
        machine.Lights.Should().Be(new S100PanelLights(0, 0, Fetch, InterruptsEnabled: false, Run: false, Wait: true, Hold: false));
        ulong before = machine.Processor.CycleCount;
        machine.Run(Press);
        machine.Lights.Address.Should().Be(0);
        machine.Processor.CycleCount.Should().Be(before + Press, "the CPU keeps counting its wait states");

        machine.Reset();
        machine.Processor.IsHeld.Should().BeFalse("the reset ends the wait state");
        machine.Run(Press);
        machine.Lights.Should().Be(new S100PanelLights(0, 0, Fetch, InterruptsEnabled: false, Run: false, Wait: true, Hold: false));
    }

    /// <summary>
    ///  The manual's Test Program 1, keyed in with DEPOSIT and DEPOSIT NEXT, checked with EXAMINE NEXT, and stepped a
    ///  machine cycle at a time with the lights it gives for each.
    /// </summary>
    [TestMethod]
    public void TestProgram1StepsAsTheManualSays()
    {
        byte[] program = [0xDB, 0xFF, 0xD3, 0xFF, 0xC3, 0x00, 0x00];
        ImsaiMachine machine = new(new ImsaiConfiguration());
        KeyIn(machine, program);

        machine.FrontPanel.Switches = 0;
        Do(machine, panel => panel.Examine());
        for (int address = 0; address < program.Length; address++)
        {
            Check(machine, (ushort)address, program[address], Fetch);
            Do(machine, panel => panel.ExamineNext());
        }

        Do(machine, panel => panel.Examine());
        Check(machine, 0, 0xDB, Fetch);
        Step(machine);
        Check(machine, 1, 0xFF, MemoryRead);

        // The input cycle shows the high 8 switches, and follows them as they move.
        Step(machine);
        Check(machine, 0xFFFF, 0x00, InputRead);
        machine.FrontPanel.Switches = 0x5A00;
        Check(machine, 0xFFFF, 0x5A, InputRead);
        Step(machine);
        Check(machine, 2, 0xD3, Fetch);
        Step(machine);
        Check(machine, 3, 0xFF, MemoryRead);

        // Moving the switches no longer matters: the accumulator holds what was read. A deposit does nothing
        // in an output cycle.
        Step(machine);
        machine.FrontPanel.Switches = 0xFF12;
        Do(machine, panel => panel.Deposit());
        machine.Bus.Peek(0xFFFF).Should().Be(0);
        Check(machine, 0xFFFF, 0x5A, OutputWrite);
        machine.Bus.ProgrammedOutput.Should().Be(0, "the output cycle has not finished");
        Step(machine);
        machine.Bus.ProgrammedOutput.Should().Be(0x5A);
        Check(machine, 4, 0xC3, Fetch);
        Step(machine);
        Check(machine, 5, 0x00, MemoryRead);
        Step(machine);
        Check(machine, 6, 0x00, MemoryRead);
        Step(machine);
        Check(machine, 0, 0xDB, Fetch);
    }

    /// <summary>
    ///  The manual's Test Program 2 shows the high switches in the PROGRAMMED OUTPUT lights as it runs, until STOP
    ///  stops it at an opcode fetch; RESET lights all 8 and stops the CPU at 0.
    /// </summary>
    [TestMethod]
    public void TestProgram2FollowsTheSwitches()
    {
        ImsaiMachine machine = new(new ImsaiConfiguration());
        KeyIn(machine, [0xDB, 0xFF, 0x2F, 0xD3, 0xFF, 0xC3, 0x00, 0x00]);
        machine.FrontPanel.Switches = 0;
        machine.FrontPanel.Examine();

        // RUN waits for the EXAMINE to finish.
        machine.FrontPanel.Run();
        foreach (byte value in (byte[])[0x5A, 0xA5, 0xFF, 0x00])
        {
            machine.FrontPanel.Switches = (ushort)(value << 8);
            machine.Run(Press);
            machine.Bus.ProgrammedOutput.Should().Be((byte)~value);
            machine.Lights.Run.Should().BeTrue();
        }

        // Over the loop's length, so that STOP is pressed in every kind of cycle.
        for (int offset = 0; offset < 40; offset++)
        {
            machine.Run((ulong)offset);
            Do(machine, panel => panel.Stop());
            machine.Lights.Run.Should().BeFalse();
            machine.Lights.Wait.Should().BeTrue();
            machine.Lights.Status.Should().Be(Fetch);
            machine.Lights.Address.Should().BeOneOf([0, 2, 3, 5]);
            Do(machine, panel => panel.Run());
            machine.Lights.Run.Should().BeTrue();
        }

        machine.Reset();
        machine.Run(Press);
        machine.Bus.ProgrammedOutput.Should().Be(0);
        Check(machine, 0, 0xDB, Fetch);
    }

    /// <summary>
    ///  While the CPU runs, the switches but STOP do nothing.
    /// </summary>
    [TestMethod]
    public void OnlyStopWorksWhileRunning()
    {
        ImsaiMachine machine = new(new ImsaiConfiguration());

        // JMP 0.
        KeyIn(machine, [0xC3, 0x00, 0x00]);
        machine.FrontPanel.Switches = 0;
        Do(machine, panel => panel.Examine());
        Do(machine, panel => panel.Run());
        machine.FrontPanel.Switches = 0x1234;
        Do(machine, panel => panel.Examine());
        Do(machine, panel => panel.ExamineNext());
        Do(machine, panel => panel.SingleStep());
        Do(machine, panel => panel.Deposit());
        Do(machine, panel => panel.DepositNext());
        machine.Lights.Run.Should().BeTrue();
        machine.Lights.Address.Should().BeLessThan(3);
        machine.Bus.Peek(0).Should().Be(0xC3);
        Do(machine, panel => panel.Stop());
        machine.Lights.Address.Should().Be(0);

        // RUN and STOP together, from a cycle that is not a fetch, still reach the next one.
        Step(machine);
        machine.FrontPanel.Run();
        Do(machine, panel => panel.Stop());
        machine.Lights.Run.Should().BeFalse();
        Check(machine, 0, 0xC3, Fetch);
    }

    /// <summary>
    ///  A stack cycle and a halt light their status lights, and STOP does not reach a halted CPU, which fetches
    ///  nothing.
    /// </summary>
    [TestMethod]
    public void StatusShowsTheStackAndHalt()
    {
        ImsaiMachine machine = new(new ImsaiConfiguration());

        // LXI SP,$0100 / PUSH B / POP B / HLT.
        KeyIn(machine, [0x31, 0x00, 0x01, 0xC5, 0xC1, 0x76]);
        machine.FrontPanel.Switches = 0;
        Do(machine, panel => panel.Examine());
        byte[] status = [Fetch, MemoryRead, MemoryRead, Fetch, 0x04, 0x04, Fetch, 0x86, 0x86, Fetch];
        foreach (byte expected in status)
        {
            machine.Lights.Status.Should().Be(expected);
            Step(machine);
        }

        machine.Lights.Status.Should().Be(0x8A);
        machine.Lights.Wait.Should().BeTrue("the 8080 raises WAIT in a halt too");

        // An EXAMINE pressed here waits for fetches that never come, and RUN drops it.
        Do(machine, panel => panel.Examine());
        machine.Lights.Status.Should().Be(0x8A);
        Do(machine, panel => panel.Run());
        Do(machine, panel => panel.Stop());
        machine.Lights.Run.Should().BeTrue();
        machine.Reset();
        machine.Run(Press);
        machine.Lights.Run.Should().BeFalse();
        Check(machine, 0, 0x31, Fetch);
    }

    /// <summary>
    ///  EXAMINE pressed in an operand's cycle gives the CPU its <c>JMP</c> as the operand and the low switches as an
    ///  opcode. When that is <c>HLT</c> the CPU halts before the panel is done, and RUN frees the bus.
    /// </summary>
    [TestMethod]
    public void RunFreesTheBusAfterAnExamineThatHalts()
    {
        ImsaiMachine machine = new(new ImsaiConfiguration());

        // MVI A,0.
        KeyIn(machine, [0x3E, 0x00]);
        machine.FrontPanel.Switches = 0;
        Do(machine, panel => panel.Examine());
        Step(machine);
        Check(machine, 1, 0x00, MemoryRead);
        machine.FrontPanel.Switches = 0x0076;
        Do(machine, panel => panel.Examine());
        machine.Lights.Status.Should().Be(0x8A);
        machine.FrontPanel.DrivesData.Should().BeTrue();
        Do(machine, panel => panel.Run());
        machine.FrontPanel.DrivesData.Should().BeFalse();
    }

    /// <summary>
    ///  A deposit past the RAM is lost, and reads there give $FF.
    /// </summary>
    [TestMethod]
    public void AddressesPastTheRamReadHigh()
    {
        ImsaiMachine machine = new(new ImsaiConfiguration { RamKilobytes = 4 });
        machine.Run(Press);
        machine.FrontPanel.Switches = 0x0FFF;
        Do(machine, panel => panel.Examine());
        machine.FrontPanel.Switches = 0x12;
        Do(machine, panel => panel.Deposit());
        Check(machine, 0x0FFF, 0x12, Fetch);
        Do(machine, panel => panel.DepositNext());
        Check(machine, 0x1000, 0xFF, Fetch);
        machine.Bus.Area(0x0FFF).Should().Be(ImsaiMemoryArea.Ram);
        machine.Bus.Area(0x1000).Should().Be(ImsaiMemoryArea.None);
    }

    /// <summary>
    ///  The SIO 2's ports: each low address bit chooses a part, the control port reads 1 in its unused bits, and other
    ///  ports read $FF.
    /// </summary>
    [TestMethod]
    public void TheSioDecodesItsPorts()
    {
        ImsaiMachine machine = new(new ImsaiConfiguration());
        ImsaiBus bus = machine.Bus;
        ImsaiSio2 sio = machine.Bus.Sio ?? throw new InvalidOperationException("The SIO 2 is missing.");
        bus.Out(0x03, 0xCA);
        bus.Out(0x03, 0x27);
        sio.ChannelA.Mode.Should().Be(0xCA);
        sio.ChannelA.Command.Should().Be(0x27);
        sio.ChannelB.Mode.Should().Be(0);
        bus.Out(0x05, 0x4E);
        sio.ChannelB.Mode.Should().Be(0x4E);
        bus.In(0x03).Should().Be(Usart8251.TransmitReadyBit | Usart8251.TransmitEmptyBit);
        (bus.In(0x08) & 0x33).Should().Be(0x33);
        bus.In(0x00).Should().Be(0xFF);
        bus.In(0x01).Should().Be(0xFF);
        bus.In(0x12).Should().Be(0xFF);

        // An address that chooses both channels writes both.
        bus.Out(0x07, 0x40);
        sio.ChannelA.Mode.Should().Be(0);
        sio.ChannelB.Mode.Should().Be(0);
    }

    /// <summary>
    ///  A channel's interrupt follows its enable bit in the control port, and EXTERNAL CLEAR resets the board but not
    ///  the CPU.
    /// </summary>
    [TestMethod]
    public void TheSioRequestsInterruptsWhenEnabled()
    {
        ImsaiMachine machine = new(new ImsaiConfiguration());
        ImsaiBus bus = machine.Bus;
        ImsaiSio2 sio = machine.Bus.Sio ?? throw new InvalidOperationException("The SIO 2 is missing.");
        bus.Out(0x05, 0x4E);
        bus.Out(0x05, 0x27);
        sio.InterruptB.Should().BeFalse();
        bus.Out(0x08, 0x10);
        sio.InterruptB.Should().BeTrue();
        sio.InterruptA.Should().BeFalse();
        bus.Out(0xFF, 0x12);
        machine.ExternalClear();
        sio.InterruptB.Should().BeFalse();
        sio.ChannelB.Mode.Should().Be(0);
        bus.ProgrammedOutput.Should().Be(0x12);
    }

    /// <summary>
    ///  Characters go out at the board's baud rate: 16 clocks a bit, with the 2 MHz clock divided by 13 at 9600 baud.
    /// </summary>
    /// <param name="baud">The baud rate.</param>
    /// <param name="cycles">The CPU cycles an 8-bit character with one stop bit takes.</param>
    [TestMethod]
    [DataRow(9600, 2080)]
    [DataRow(300, 66560)]
    [DataRow(75, 266240)]
    [DataRow(110, 183040)]
    public void TheSioDividesTheClock(int baud, int cycles)
    {
        ImsaiSio2 sio = new(basePort: 0x10, baud);
        sio.Write(0x13, 0x4E);
        sio.ChannelA.CyclesPerCharacter.Should().Be(cycles);
    }

    /// <summary>
    ///  Settings out of range are refused.
    /// </summary>
    [TestMethod]
    public void SettingsAreChecked()
    {
        Action memory = () => _ = new ImsaiMachine(new ImsaiConfiguration { RamKilobytes = 65 });
        memory.Should().Throw<ArgumentException>();
        Action baud = () => _ = new ImsaiMachine(new ImsaiConfiguration { BaudRate = 19200 });
        baud.Should().Throw<ArgumentException>();
    }

    private static void KeyIn(ImsaiMachine machine, byte[] program)
    {
        machine.Reset();
        machine.Run(Press);
        for (int index = 0; index < program.Length; index++)
        {
            machine.FrontPanel.Switches = program[index];
            if (index == 0) { Do(machine, panel => panel.Deposit()); }
            else { Do(machine, panel => panel.DepositNext()); }
            Check(machine, (ushort)index, program[index], Fetch);
        }
    }

    private static void Step(ImsaiMachine machine) => Do(machine, panel => panel.SingleStep());

    private static void Do(ImsaiMachine machine, Action<S100FrontPanel> press)
    {
        press(machine.FrontPanel);
        machine.Run(Press);
    }

    private static void Check(ImsaiMachine machine, ushort address, byte data, byte status) =>
        machine.Lights.Should().Be(
            new S100PanelLights(address, data, status, InterruptsEnabled: false, Run: false, Wait: true, Hold: false));
}
