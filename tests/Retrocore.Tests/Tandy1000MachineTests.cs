// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I8086;
using Retrocore.Machines;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Pc;
using Retrocore.Machines.Tandy1000;
using Retrocore.Media;
using Retrocore.Media.Floppy;

namespace Retrocore.Tests;

/// <summary>
///  The Tandy 1000's memory map, ports and wait states, with programs in place of its BIOS.
/// </summary>
[TestClass]
public class Tandy1000MachineTests
{
    private const int Memory256K = 0x40000;

    private static readonly I8086BusAccess s_memoryRead = new(
        I8086BusCycle.MemoryRead,
        IsWord: false,
        I8086Segment.Data,
        IsLocked: false);

    private static readonly I8086BusAccess s_portWrite = s_memoryRead with { Cycle = I8086BusCycle.IoWrite };

    private static readonly I8086BusAccess s_portRead = s_memoryRead with { Cycle = I8086BusCycle.IoRead };

    // A machine whose BIOS is a program at F000:0000, where the reset vector jumps.
    private static Tandy1000Machine Create(
        Tandy1000Model model = Tandy1000Model.Tandy1000,
        params ReadOnlySpan<byte> program) => new(Roms(program), model, Memory256K);

    private static Tandy1000Roms Roms(params ReadOnlySpan<byte> program)
    {
        byte[] bios = new byte[Tandy1000Roms.BiosSpace / 2];
        program.CopyTo(bios);
        ReadOnlySpan<byte> jump = [0xEA, 0x00, 0x00, 0x00, 0xF0];
        jump.CopyTo(bios.AsSpan(0x7FF0));
        return new(bios, new byte[Tandy1000Video.CharacterSize]);
    }

    private static int PortWaits(Tandy1000Bus bus, uint port, byte value) =>
        bus.Write(port, s_portWrite, value).WaitClocks;

    /// <summary>
    ///  Matches the clock trace of c83cf23bf, which clocks all adapters even when idle.
    /// </summary>
    /// <param name="fast">Whether testing primarily at the SX's faster speed.</param>
    /// <param name="mouse">Whether the mouse replaces the serial line.</param>
    /// <param name="expected">The original trace hash.</param>
    [TestMethod]
    [DataRow(false, false, "2B1F0DBDBBCA049F")]
    [DataRow(true, false, "EA3651C1D692A77F")]
    [DataRow(false, true, "45F06B821885935F")]
    [DataRow(true, true, "4535397479F28A5E")]
    public void IdleDevicesMatchTheOriginalClockTrace(bool fast, bool mouse, string expected)
    {
        Tandy1000Bus bus = new Tandy1000Machine(
            Roms(),
            Tandy1000Model.Tandy1000Sx,
            Memory256K,
            mouse ? Tandy1000Serial.Mouse : Tandy1000Serial.Line).Bus;

        PcSerialAdapter serial = bus.Serial ?? throw new AssertFailedException("No serial board.");
        if (fast) { bus.Out(0x62, 8); }
        bus.Out(0x3FB, 0x83);
        bus.Out(0x3F8, mouse ? (byte)96 : (byte)1);
        bus.Out(0x3FB, 0x03);
        bus.Out(0x3F9, 0x01);
        bus.Out(0x3FC, mouse ? (byte)0x0B : (byte)0x08);
        ulong trace = 0;
        for (int clock = 0; clock < 600_000; clock++)
        {
            switch (clock)
            {
                case 910: bus.Keyboard.SetKey(Tandy1000Key.A, down: true); break;
                case 974: bus.Keyboard.SetKey(Tandy1000Key.A, down: false); break;
                case 20_039: bus.Joysticks.Set(0, 0.28f, 0.91f, button1: false, button2: true); break;
                case 20_089: bus.Out(0x201, 0); break;
                case 21_011: bus.Joysticks.Unplug(0); break;
                case 32_011: bus.Out(0x37A, 0x10); break;
                case 40_309: bus.Out(0x62, fast ? (byte)0 : (byte)8); break;
                case 40_313: bus.PrinterPort.Strobe(0x57); break;
                case 41_203: bus.Out(0x37A, 0x11); break;
                case 43_713: bus.Out(0x62, fast ? (byte)8 : (byte)0); break;
                case 49_073: bus.Typing.Type('a'); break;
                case 341_803:
                    if (serial.Mouse is { } pointer)
                    {
                        pointer.Move(-35, 14);
                        pointer.SetButtons(left: false, right: true);
                    }
                    else
                    {
                        serial.Sender.Send([0xB7, 0x19]);
                    }

                    break;
                case 344_097: bus.Out(0x3F8, 0xB8); break;
                case 387_139: serial.Uart.Receive(0x23); break;
                case 550_013: bus.Keyboard.SetKey(Tandy1000Key.CapsLock, down: true); break;
                case 575_011: bus.Keyboard.SetKey(Tandy1000Key.NumLock, down: true); break;
                case 590_000:
                    bus.Out(0x37A, 0x10);
                    bus.Out(0x37A, 0x11);
                    break;
                // Change speed without a port wake. The printer sees the divider's remainder on its first clock.
                case 590_101: bus.Ppi.Write(2, fast ? (byte)0 : (byte)8); break;
                case 590_130:
                    SlowPrinter connected = new(fast ? 4 : 3);
                    connected.Strobe(0x58);
                    bus.PrinterPort.Connect(connected);
                    break;
            }

            bus.Tick();
            trace = (trace * 1_099_511_628_211) ^ bus.Interrupts.Requests;
            trace = (trace * 1_099_511_628_211) ^ (uint)bus.Keyboard.Pending;
            trace = (trace * 1_099_511_628_211) ^ bus.Keyboard.Data;
            trace = (trace * 1_099_511_628_211) ^ (uint)bus.PrinterPort.Lines;
            trace = (trace * 1_099_511_628_211) ^ (serial.Uart.IsTransmitting ? 1UL : 0);
            if (bus.Keyboard.Interrupt && clock % 271 == 0)
            {
                bus.Out(0x61, 0x80);
                bus.Out(0x61, 0);
            }

            if (serial.Uart.HasData) { trace = (trace * 1_099_511_628_211) ^ serial.ReadPort(0x3F8); }
            if (clock is >= 20_089 and < 29_000 && clock % 13 == 0)
            {
                trace = (trace * 1_099_511_628_211) ^ bus.In(0x201);
            }
        }

        Assert.AreEqual(expected, trace.ToString("X16"));
    }

    /// <summary>
    ///  Port A0h moves the shared RAM, which hides the CPU's own there, and the window at B8000h shows the page that
    ///  port 3DFh gives.
    /// </summary>
    [TestMethod]
    public void TheSharedRamMoves()
    {
        Tandy1000Bus bus = Create().Bus;
        bus.AreaAt(0x00000).Should().Be(Tandy1000MemoryArea.SharedRam);
        bus.AreaAt(0x20000).Should().Be(Tandy1000MemoryArea.Empty);

        bus.Out(0xA0, 0x02);
        bus.AreaAt(0x1FFFF).Should().Be(Tandy1000MemoryArea.Ram);
        bus.AreaAt(0x20000).Should().Be(Tandy1000MemoryArea.SharedRam);
        bus.AreaAt(0x3FFFF).Should().Be(Tandy1000MemoryArea.SharedRam);
        bus.AreaAt(0x40000).Should().Be(Tandy1000MemoryArea.Empty);
        bus.Peek(0x40000).Should().Be(0xFF);
        bus.AreaAt(0xB7FFF).Should().Be(Tandy1000MemoryArea.Empty);
        bus.AreaAt(0xB8000).Should().Be(Tandy1000MemoryArea.VideoWindow);
        bus.AreaAt(0xC0000).Should().Be(Tandy1000MemoryArea.Empty);

        bus.Out(0x3DF, 0x30);
        bus.Poke(0xB8001, 0x5A);
        bus.Peek(0x38001).Should().Be(0x5A);
        bus.Poke(0x00001, 0x33);
        bus.Out(0xA0, 0x0A);
        bus.Peek(0x00001).Should().Be(0x33);
        bus.AreaAt(0x20000).Should().Be(Tandy1000MemoryArea.Empty);
    }

    /// <summary>
    ///  A 32K BIOS is there twice, and cannot be written.
    /// </summary>
    [TestMethod]
    public void TheBiosRepeats()
    {
        Tandy1000Bus bus = Create(program: [0x12, 0x34]).Bus;
        bus.Poke(0xF0000, 0);
        bus.Peek(0xF0000).Should().Be(0x12);
        bus.Peek(0xF8001).Should().Be(0x34);
        bus.Peek(0xFFFF0).Should().Be(0xEA);
    }

    /// <summary>
    ///  Only the SX lets port A0h bit 0 take the video's addresses and ports away.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="expected">What answers at B8000h then.</param>
    [TestMethod]
    [DataRow(Tandy1000Model.Tandy1000, Tandy1000MemoryArea.VideoWindow)]
    [DataRow(Tandy1000Model.Tandy1000Sx, Tandy1000MemoryArea.Empty)]
    public void TheSxTurnsItsVideoOff(Tandy1000Model model, Tandy1000MemoryArea expected)
    {
        Tandy1000Bus bus = Create(model).Bus;
        bus.Out(0xA0, 0x01);
        bus.AreaAt(0xB8000).Should().Be(expected);
        bus.In(0x3DA).Should().Be(expected == Tandy1000MemoryArea.Empty ? (byte)0xFF : bus.Video.Read(0xA));
        bus.AreaAt(0x00000).Should().Be(Tandy1000MemoryArea.SharedRam);
    }

    /// <summary>
    ///  The timer's wave sounds only while port 61h bit 1 lets it out.
    /// </summary>
    [TestMethod]
    public void TheTimerSoundsWhenLetOut()
    {
        Tandy1000Bus bus = Create().Bus;
        bus.Out(0x63, 0x98);
        bus.Out(0x43, 0xB6);
        bus.Out(0x42, 0x10);
        bus.Out(0x42, 0x00);
        foreach (byte control in (byte[])[0x01, 0x03])
        {
            bus.Out(0x61, control);
            HashSet<bool> levels = [];
            for (int clock = 0; clock < 1000; clock++)
            {
                bus.Tick();
                levels.Add(bus.Sound.Timer);
            }

            levels.Should().BeEquivalentTo(control == 0x01 ? new[] { false } : [false, true]);
        }
    }

    /// <summary>
    ///  On the SX port 3F1h swaps the drives, and leaves the motor on; on the 1000 it is the output register again.
    /// </summary>
    [TestMethod]
    public void TheSxSwapsItsDrives()
    {
        Tandy1000Bus bus = Create(Tandy1000Model.Tandy1000Sx).Bus;
        bus.Out(0x3F2, 0x1C);
        bus.Floppy.SelectedDrive.Should().Be(0);
        bus.Out(0x3F1, 0x02);
        bus.Floppy.SelectedDrive.Should().Be(1);
        bus.Floppy.MotorOn.Should().BeTrue();
        bus.Out(0x3F2, 0x1D);
        bus.Floppy.SelectedDrive.Should().Be(0);
        bus.Out(0x3F1, 0x00);
        bus.Floppy.SelectedDrive.Should().Be(1);

        bus = Create().Bus;
        bus.Out(0x3F2, 0x1C);
        bus.Out(0x3F1, 0x01);
        bus.Floppy.SelectedDrive.Should().Be(1);
        bus.Floppy.MotorOn.Should().BeFalse();
    }

    /// <summary>
    ///  A port takes one wait state and the sound chip 32 of its clocks, which are more of the SX's faster ones.
    /// </summary>
    [TestMethod]
    public void PortsWait()
    {
        Tandy1000Bus bus = Create(Tandy1000Model.Tandy1000Sx).Bus;
        bus.DotsPerClock.Should().Be(3);
        PortWaits(bus, 0xC0, 0x9F).Should().Be(43);
        PortWaits(bus, 0x62, 0x08).Should().Be(1);
        bus.DotsPerClock.Should().Be(2);
        PortWaits(bus, 0xC0, 0x9F).Should().Be(64);
        bus.Read(0x61, s_portRead, out _).WaitClocks.Should().Be(1);

        bus = Create().Bus;
        bus.Out(0x63, 0x98);
        bus.Out(0x62, 0x08);
        bus.DotsPerClock.Should().Be(3);
    }

    /// <summary>
    ///  The shared RAM holds the CPU until its turn has gone by, none to two wait states; the rest of memory never does.
    /// </summary>
    [TestMethod]
    public void TheSharedRamWaits()
    {
        Tandy1000Bus bus = Create().Bus;
        bus.Out(0xA0, 0x02);
        string shared = "";
        for (int clock = 0; clock < 8; clock++)
        {
            shared += bus.Read(0x20000, s_memoryRead, out _).WaitClocks;
            bus.Read(0xB8000, s_memoryRead, out _).WaitClocks.Should().Be((byte)(shared[^1] - '0'));
            bus.Read(0x00000, s_memoryRead, out _).WaitClocks.Should().Be(0);
            bus.Read(0xF0000, s_memoryRead, out _).WaitClocks.Should().Be(0);
            bus.Tick();
        }

        // Three dots a clock against turns of eight: the ask moves through all eight dots of the pair.
        shared.Distinct().Order().Should().Equal('0', '1', '2');
    }

    /// <summary>
    ///  The timer interrupts the CPU through the interrupt controller.
    /// </summary>
    [TestMethod]
    public void TheTimerInterrupts()
    {
        // The program sets vector 8 to the handler at F000:0040, starts counter 0 in mode 2 with a count
        // of 100, and halts in a loop.
        Tandy1000Machine machine = Create(program:
        [
            0xFA,
            0xB0, 0x02, 0xE6, 0xA0,
            0x31, 0xC0, 0x8E, 0xD8, 0x8E, 0xD0, 0xBC, 0x00, 0x04,
            0xC7, 0x06, 0x20, 0x00, 0x40, 0x00,
            0xC7, 0x06, 0x22, 0x00, 0x00, 0xF0,
            0xB0, 0x13, 0xE6, 0x20, 0xB0, 0x08, 0xE6, 0x21, 0xB0, 0x09, 0xE6, 0x21,
            0xB0, 0x34, 0xE6, 0x43, 0xB0, 0x64, 0xE6, 0x40, 0xB0, 0x00, 0xE6, 0x40,
            0xFB,
            0xF4,
            0xEB, 0xFD,
            .. new byte[0x40 - 0x36],
            0xFF, 0x06, 0x00, 0x05, 0xB0, 0x20, 0xE6, 0x20, 0xCF
        ]);

        // Half a period on from an interrupt, whose handler is long done.
        machine.RunTo((100 * 12 * 50) + 600);
        int count = machine.Bus.Peek(0x500);
        count.Should().BeInRange(45, 50);
        machine.Bus.Interrupts.InService.Should().Be(0);
    }

    /// <summary>
    ///  The keyboard's code interrupts and stays at port 60h until port 61h bit 7 clears it.
    /// </summary>
    [TestMethod]
    public void TheKeyboardInterrupts()
    {
        Tandy1000Bus bus = Create().Bus;
        InitializeInterrupts(bus);
        bus.Out(0x63, 0x98);
        bus.Out(0x61, 0x00);
        bus.Keyboard.SetKey(Tandy1000Key.A, down: true);
        for (int clock = 0; clock < 100_000 && !bus.Keyboard.Interrupt; clock++) { bus.Tick(); }
        Requests(bus).Should().Be(0x02);
        bus.In(0x60).Should().Be((byte)Tandy1000Key.A);
        bus.Out(0x61, 0x80);
        bus.Tick();
        Requests(bus).Should().Be(0);
        bus.In(0x60).Should().Be(0);
        bus.In(0x61).Should().Be(0x80);
    }

    /// <summary>
    ///  The floppy controller's interrupt gets out only with bit 3 of its output register, whose bit 2 resets it.
    /// </summary>
    [TestMethod]
    public void TheDriveRegisterGatesTheInterrupt()
    {
        Tandy1000Bus bus = Create().Bus;
        InitializeInterrupts(bus);
        bus.Out(0x3F2, 0x04);
        for (int clock = 0; clock < 20_000 && !bus.Floppy.Controller.Interrupt; clock++) { bus.Tick(); }
        bus.Floppy.Controller.Interrupt.Should().BeTrue();
        Requests(bus).Should().Be(0);
        bus.Out(0x3F2, 0x1D);
        bus.Tick();
        Requests(bus).Should().Be(0x40);
        bus.Floppy.SelectedDrive.Should().Be(1);
        bus.Floppy.IsMotorOn(1).Should().BeTrue();
        (bus.In(0x3F4) & 0x80).Should().Be(0x80);
        bus.Out(0x3F2, 0x19);
        bus.Tick();
        Requests(bus).Should().Be(0);
    }

    /// <summary>
    ///  Port 37Ah bit 0 strobes a character out of port 378h, and the printer's answer interrupts when bit 4 allows it.
    /// </summary>
    [TestMethod]
    public void ThePrinterTakesACharacter()
    {
        Tandy1000Bus bus = Create().Bus;
        InitializeInterrupts(bus);
        bus.Out(0x378, 0x41);
        bus.In(0x378).Should().Be(0x41);
        (bus.In(0x379) & 0xF8).Should().Be(0xD8);
        bus.Out(0x37A, 0x1D);
        (bus.In(0x379) & 0xF8).Should().Be(0x98);
        bus.In(0x37A).Should().Be(0xFD);
        bus.PrinterPort.Device.Held.ToArray().Should().Equal((byte)0x41);
        bus.Out(0x37A, 0x1D);
        bus.PrinterPort.Device.Held.Length.Should().Be(1);

        const int PrinterRequest = 0x80;
        for (int clock = 0; clock < 100_000 && (bus.Interrupts.Requests & PrinterRequest) == 0; clock++) { bus.Tick(); }
        (bus.Interrupts.Requests & PrinterRequest).Should().Be(PrinterRequest);
    }

    /// <summary>
    ///  The RS-232 board is at 3F8h, as far as address lines 3 to 9 say, only when it is fitted. It interrupts on line 4
    ///  when OUT 2 lets it, and a reset clears it.
    /// </summary>
    [TestMethod]
    public void TheSerialBoardIsAtCom1()
    {
        Tandy1000Machine without = Create();
        without.Bus.Serial.Should().BeNull();
        without.Bus.In(0x3FD).Should().Be(0xFF);
        without.Devices.Should().HaveCount(3);

        Tandy1000Machine machine = new(Roms(), serial: Tandy1000Serial.Line);
        machine.Devices.Select(device => device.Id).Should().Equal("disk0", "disk1", "printer", "serial");
        Tandy1000Bus bus = machine.Bus;
        bus.In(0x3FD).Should().Be(0x60);
        bus.In(0x7FD).Should().Be(0x60);
        bus.In(0x2FD).Should().Be(0xFF);
        InitializeInterrupts(bus);
        bus.Out(0x3F9, 0x02);
        Request().Should().Be(0);
        bus.Out(0x3FC, 0x08);
        Request().Should().Be(0x10);
        bus.In(0x3FA).Should().Be(0x02, "the holding register is empty, and saying so ends the interrupt");
        Request().Should().Be(0);
        machine.Reset();
        bus.In(0x3F9).Should().Be(0);

        new Tandy1000Machine(Roms(), serial: Tandy1000Serial.Mouse).Devices.Should().HaveCount(3);

        int Request()
        {
            for (int clock = 0; clock < 20; clock++) { bus.Tick(); }
            return bus.Interrupts.Requests & 0x10;
        }
    }

    /// <summary>
    ///  The board's rate is its crystal's, whatever the CPU's speed: a character at 9600 baud takes 1920 cycles of
    ///  1.8432 MHz, 14,915 dots, and up to two more cycles, of about 8 dots, to start.
    /// </summary>
    /// <param name="speed">What port 62h gets.</param>
    /// <param name="dotsPerClock">The dots of a CPU clock.</param>
    [TestMethod]
    [DataRow((byte)0x00, 3)]
    [DataRow((byte)0x08, 2)]
    public void TheSerialRateIsTheCrystals(byte speed, int dotsPerClock)
    {
        Tandy1000Bus bus = new Tandy1000Machine(Roms(), Tandy1000Model.Tandy1000Sx, serial: Tandy1000Serial.Line).Bus;
        PcSerialAdapter serial = bus.Serial ?? throw new AssertFailedException("There is no board.");
        bus.Out(0x62, speed);
        bus.DotsPerClock.Should().Be(dotsPerClock);
        bus.Out(0x3FB, 0x83);
        bus.Out(0x3F8, 12);
        bus.Out(0x3FB, 0x03);
        bus.Out(0x3F8, 0x55);
        ulong start = bus.Dots;
        while (serial.Device.Held.IsEmpty && bus.Dots - start < 20_000) { bus.Tick(); }
        serial.Device.Held.ToArray().Should().Equal((byte)0x55);
        (bus.Dots - start).Should().BeInRange(14_914, 14_935);
    }

    /// <summary>
    ///  A reset brings the CPU back to the BIOS and the SX to its slow clock, and leaves the RAM alone.
    /// </summary>
    [TestMethod]
    public void AResetStartsAgain()
    {
        Tandy1000Machine machine = Create(Tandy1000Model.Tandy1000Sx, 0xFA, 0xF4);
        machine.Run(1000);
        machine.Processor.IsHalted.Should().BeTrue();
        machine.Bus.Out(0x62, 0x08);
        machine.Bus.Poke(0x1234, 0x56);
        machine.Reset();
        machine.Processor.Registers.CS.Should().Be(0xFFFF);
        machine.Bus.DotsPerClock.Should().Be(3);
        machine.Bus.Peek(0x1234).Should().Be(0x56);
    }

    /// <summary>
    ///  Typed characters press the keys that give them, with the shifts let go after.
    /// </summary>
    [TestMethod]
    public void TypingPressesKeys()
    {
        Tandy1000Bus bus = Create().Bus;
        bus.Out(0x63, 0x98);
        bus.Out(0x61, 0x00);
        foreach (char character in "aB\r\n") { bus.Typing.Type(character).Should().BeTrue(); }
        bus.Typing.Type(0xE9).Should().BeFalse();
        bus.Typing.Pending.Should().Be(3);

        List<int> codes = [];
        for (int clock = 0; clock < 2_000_000; clock++)
        {
            bus.Tick();
            if (!bus.Keyboard.Interrupt) { continue; }
            codes.Add(bus.In(0x60));
            bus.Out(0x61, 0x80);
            bus.Out(0x61, 0x00);
        }

        const int Up = 0x80;
        int shift = (int)Tandy1000Key.LeftShift;
        int a = (int)Tandy1000Key.A;
        int b = (int)Tandy1000Key.B;
        int enter = (int)Tandy1000Key.Enter;
        codes.Should().Equal(a, a | Up, shift, b, b | Up, shift | Up, enter, enter | Up);
        bus.Typing.Pending.Should().Be(0);
    }

    // The keyboard's and the floppy controller's requests: the 6845, not programmed, may hold its own.
    private static int Requests(Tandy1000Bus bus) => bus.Interrupts.Requests & 0x42;

    private static void InitializeInterrupts(Tandy1000Bus bus)
    {
        bus.Out(0x20, 0x13);
        bus.Out(0x21, 0x08);
        bus.Out(0x21, 0x09);
    }

    /// <summary>
    ///  A debugger steps instructions from the reset vector, sees the bytes that the bus moves, and is told when the CPU
    ///  waits.
    /// </summary>
    [TestMethod]
    public void InstructionsStep()
    {
        // mov al, 5Ah; mov [1234h], al; out 61h, al; hlt
        IMachine machine = Create(Tandy1000Model.Tandy1000, 0xB0, 0x5A, 0xA2, 0x34, 0x12, 0xE6, 0x61, 0xF4);
        ((IMachineLifecycle)machine).AtResetEntry.Should().BeTrue();
        machine.StepInstruction(1024).Stop.Should().Be(StepStop.InstructionRetired);
        machine.Cpu.ProgramCounter.Should().Be(0xF0000);
        machine.StepInstruction(1024).Stop.Should().Be(StepStop.InstructionRetired);
        machine.Cpu.ProgramCounter.Should().Be(0xF0002);
        machine.Cpu.TryGetRegister("AL", out uint value).Should().BeTrue();
        value.Should().Be(0x5A);

        List<(BusOperation, uint, ushort)> moved = [];
        while (machine.Cpu.Status == ProcessorExecutionStatus.Running)
        {
            machine.StepCycle();
            ProcessorCycle cycle = machine.LastCycle;
            if (cycle.Operation != BusOperation.None && !cycle.IsOpcodeFetch)
            {
                moved.Add((cycle.Operation, cycle.Address, cycle.Value));
            }
        }

        moved.Should().Equal((BusOperation.Write, 0x1234u, (ushort)0x5A), (BusOperation.IoWrite, 0x61u, (ushort)0x5A));
        machine.StepInstruction(1024).Stop.Should().Be(StepStop.Waiting);
        ((IMachineLifecycle)machine).Reset(ResetKind.Warm);
        machine.Cpu.ProgramCounter.Should().Be(0xFFFF0);
    }

    /// <summary>
    ///  A step after a run is one instruction, and one that halts with interrupts off waits whatever asks.
    /// </summary>
    [TestMethod]
    public void AStepAfterARunIsOneInstruction()
    {
        // inc ax; jmp back
        Tandy1000Machine machine = Create(Tandy1000Model.Tandy1000, 0x40, 0xEB, 0xFD);
        machine.Run(1000);
        while (!machine.Processor.IsInstructionBoundary) { machine.StepCycle(); }
        ushort before = machine.Processor.Registers.IP;
        machine.StepInstruction().Stop.Should().Be(StepStop.InstructionRetired);
        machine.Processor.Registers.IP.Should().Be((ushort)(before ^ 1));

        // cli; hlt
        machine = Create(Tandy1000Model.Tandy1000, 0xFA, 0xF4);
        InitializeInterrupts(machine.Bus);
        machine.Bus.Out(0x21, 0x00);
        machine.Bus.Interrupts.SetRequest(3, level: true);
        machine.Run(1000);
        machine.Bus.Interrupts.Interrupt.Should().BeTrue();
        machine.StepInstruction().Stop.Should().Be(StepStop.Waiting);
    }

    /// <summary>
    ///  Typing waits while the computer takes no codes, and says that the characters are still to come.
    /// </summary>
    [TestMethod]
    public void TypingWaitsForTheComputer()
    {
        Tandy1000Bus bus = Create().Bus;
        foreach (char character in "abc") { bus.Typing.Type(character); }
        for (int clock = 0; clock < 2_000_000; clock++) { bus.Tick(); }
        bus.Typing.Pending.Should().Be(3);
        bus.Keyboard.Pending.Should().Be(1);
    }

    /// <summary>
    ///  The drives take an IBM PC's disks, the printer port is a device, and the memory has its kinds.
    /// </summary>
    [TestMethod]
    public void DevicesAndMemoryShow()
    {
        IMachine machine = new Tandy1000Machine(
            new(new byte[Tandy1000Roms.BiosSpace / 2], new byte[Tandy1000Video.CharacterSize]),
            Tandy1000Model.Tandy1000Sx,
            Memory256K,
            Tandy1000Serial.None,
            PcSoundCard.None,
            vgaMonitor: null,
            hasMidiCard: false,
            new Upd765DriveKind(LastCylinder: 41),
            new Upd765DriveKind(LastCylinder: 81));

        machine.Devices.Select(device => device.Id).Should().Equal("disk0", "disk1", "printer");
        machine.Devices.Take(2).Select(device => device.Info.Tracks).Should().Equal(40, 80);
        FloppyDrive drive = (FloppyDrive)machine.Devices[1];
        drive.Media.Should().BeNull();
        drive.Insert(PcDiskFormat.Read(new byte[720 * 1024]), "blank.img", "PC");
        ((Tandy1000Machine)machine).Bus.Floppy.Disk(1).Should().BeSameAs(drive.Disk);

        IMemoryInspection memory = (IMemoryInspection)machine;
        memory.KindAt(0x00000).Should().Be(MemoryKind.Ram);
        memory.KindAt(0xB8000).Should().Be(MemoryKind.Ram);
        memory.KindAt(0xC0000).Should().Be(MemoryKind.None);
        memory.KindAt(0xF0000).Should().Be(MemoryKind.Rom);
        memory.Poke(0x1234, 0x77);
        machine.Peek(0x1234).Should().Be(0x77);
        Action poke = () => memory.Poke(0xF0000, 0);
        poke.Should().Throw<ArgumentException>();

        IKeyMatrix keys = (IKeyMatrix)machine;
        keys.Press(Tandy1000Machine.FirstMatrixKey + (int)Tandy1000Key.F1).Should().BeTrue();
        ((Tandy1000Machine)machine).Bus.Keyboard.IsDown(Tandy1000Key.F1).Should().BeTrue();
        keys.Press(0x41).Should().BeFalse();
    }

    /// <summary>
    ///  The SX has DMA, and the 1000 has it with more memory than the video's. No port past 0Fh repeats it.
    /// </summary>
    [TestMethod]
    public void TheMemoryBoardHasDma()
    {
        byte[] bios = new byte[Tandy1000Roms.BiosSpace / 2];
        Tandy1000Roms roms = new(bios, new byte[Tandy1000Video.CharacterSize]);
        const int Smallest = Tandy1000Bus.SharedSize;
        new Tandy1000Machine(roms, Tandy1000Model.Tandy1000, Smallest).Bus.Dma.Should().BeNull();
        new Tandy1000Machine(roms, Tandy1000Model.Tandy1000Sx, Smallest).Bus.Dma.Should().NotBeNull();

        foreach (Tandy1000Model model in Enum.GetValues<Tandy1000Model>())
        {
            Tandy1000Bus bus = Create(model).Bus;
            bus.Out(0x02, 0x34);
            bus.Out(0x02, 0x12);
            bus.In(0x02).Should().Be(0x34);
            bus.In(0x12).Should().Be(0xFF);
            bus.In(0x402).Should().Be(0xFF);
        }
    }

    /// <summary>
    ///  Each end of the timer's counter 1 makes DMA channel 0 read the next address, which takes the bus from the 8088.
    /// </summary>
    /// <param name="model">The model.</param>
    [TestMethod]
    [DataRow(Tandy1000Model.Tandy1000)]
    [DataRow(Tandy1000Model.Tandy1000Sx)]
    public void TheTimerRefreshesMemory(Tandy1000Model model)
    {
        const int Count = 18;
        const int Clocks = Count * 4 * 1000;
        long[] instructions = new long[2];
        for (int run = 0; run < 2; run++)
        {
            // The processor adds to AX and jumps back.
            Tandy1000Machine machine = Create(model, 0x40, 0xEB, 0xFD);
            Tandy1000Bus bus = machine.Bus;
            bus.Out(0x43, 0x54);
            bus.Out(0x41, Count);
            bus.Out(0x00, 0x00);
            bus.Out(0x00, 0x00);
            bus.Out(0x01, 0xFF);
            bus.Out(0x01, 0xFF);
            bus.Out(0x0B, 0x58);
            if (run == 1) { bus.Out(0x0A, 0x00); }

            machine.Run(Clocks);
            instructions[run] = machine.Processor.Registers.AX;
            bus.Out(0x0C, 0x00);
            int refreshed = bus.In(0x00) | (bus.In(0x00) << 8);
            refreshed.Should().BeInRange(run * 995, run * 1000);
        }

        // Of every 72 clocks the refresh takes some 9 from it.
        instructions[1].Should().BeInRange(instructions[0] * 82 / 100, instructions[0] * 93 / 100);
    }

    // A machine with the hard disk card, and its drive 0's image.
    private static Tandy1000Machine CreateWithCard(Tandy1000Model model, out MemoryBlockDevice disk)
    {
        Tandy1000Roms roms = Roms(0xEB, 0xFE);
        Tandy1000Machine machine = new(new(roms.Bios.Span, roms.Characters.Span, XtFixedDiskTests.Rom()), model, Memory256K);
        disk = new(new byte[615 * 4 * 17 * 512], isReadOnly: false);
        Card(machine).Drives[0].Mount(disk, "disk.img", "img");
        return machine;
    }

    private static XtFixedDiskAdapter Card(Tandy1000Machine machine) =>
        machine.Bus.FixedDisks ?? throw new AssertFailedException("There is no card.");

    /// <summary>
    ///  The hard disk card's BIOS is at C8000h and its ports at 320h to 323h, and without the card nothing is there. A
    ///  1000 with no DMA can't have it.
    /// </summary>
    /// <param name="model">The model.</param>
    [TestMethod]
    [DataRow(Tandy1000Model.Tandy1000)]
    [DataRow(Tandy1000Model.Tandy1000Sx)]
    public void TheHardDiskCardIsInASlot(Tandy1000Model model)
    {
        Tandy1000Machine machine = CreateWithCard(model, out _);
        Tandy1000Bus bus = machine.Bus;
        byte[] rom = XtFixedDiskTests.Rom();
        for (uint index = 0; index < rom.Length; index++) { bus.Peek(0xC8000 + index).Should().Be(rom[index]); }
        bus.Peek(0xCA000).Should().Be(0xFF);
        ((IMemoryInspection)machine).KindAt(0xC8000).Should().Be(MemoryKind.Rom);
        ((IMemoryInspection)machine).KindAt(0xCA000).Should().Be(MemoryKind.None);
        ((IMachine)machine).Devices.Select(device => device.Id).Should().Contain(["hd0", "hd1"]);

        // The jumpers: drive 0's, no drive 1, and IRQ 2.
        bus.In(0x322).Should().Be(0xBF);
        bus.In(0x326).Should().Be(0xFF);
        machine.Run(1_000_000);
        bus.In(0x321).Should().Be(0, "the self-test is over");
        bus.Out(0x322, 0);
        bus.In(0x321).Should().Be(0x0D);
        machine.Reset();
        bus.In(0x321).Should().Be(0, "the adapter is not busy while it tests itself");

        Tandy1000Bus without = Create(model, 0xEB, 0xFE).Bus;
        without.FixedDisks.Should().BeNull();
        without.Peek(0xC8000).Should().Be(0xFF);
        without.In(0x321).Should().Be(0xFF);
    }

    /// <summary>
    ///  The first 1000 with only the video's memory has no DMA for the card, and the SX does.
    /// </summary>
    [TestMethod]
    public void TheHardDiskCardNeedsDma()
    {
        Tandy1000Roms roms = Roms(0xEB, 0xFE);
        roms = new(roms.Bios.Span, roms.Characters.Span, XtFixedDiskTests.Rom());
        Action small = () => _ = new Tandy1000Machine(roms, Tandy1000Model.Tandy1000, Tandy1000Bus.SharedSize);
        small.Should().Throw<ArgumentException>();
        Tandy1000Machine sx = new(roms, Tandy1000Model.Tandy1000Sx, Tandy1000Bus.SharedSize);
        Card(sx).Drives.Should().HaveCount(2);
    }

    /// <summary>
    ///  Sectors go between a hard disk and memory by DMA channel 3, whose page is port 82h, and the command's end is
    ///  IRQ 2.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="address">Where they go, in the CPU's own memory or the video's.</param>
    [TestMethod]
    [DataRow(Tandy1000Model.Tandy1000, 0x1F080u)]
    [DataRow(Tandy1000Model.Tandy1000, 0x20100u)]
    [DataRow(Tandy1000Model.Tandy1000Sx, 0x1F080u)]
    [DataRow(Tandy1000Model.Tandy1000Sx, 0x20100u)]
    public void TheHardDiskCardUsesDma(Tandy1000Model model, uint address)
    {
        const byte ToMemory = 0x47;
        const byte ToDisk = 0x4B;
        const int Length = 1024;

        Tandy1000Machine machine = CreateWithCard(model, out MemoryBlockDevice disk);
        Tandy1000Bus bus = machine.Bus;
        byte[] sectors = [.. Enumerable.Range(0, Length).Select(index => (byte)((index * 7) + (index >> 8)))];
        disk.WriteBlock(3, sectors.AsSpan(0, 512));
        disk.WriteBlock(4, sectors.AsSpan(512));
        bus.Out(0xA0, 0x02);
        machine.Run(1_000_000);

        Move(ToMemory, 0x08);
        Memory().Should().Equal(sectors);
        bus.Peek(address + Length).Should().Be(0);

        byte[] changed = [.. sectors.Select(value => (byte)(value ^ 0x5A))];
        for (uint index = 0; index < Length; index++) { bus.Poke(address + index, changed[index]); }
        Move(ToDisk, 0x0A);
        byte[] written = new byte[Length];
        disk.ReadBlock(3, written.AsSpan(0, 512));
        disk.ReadBlock(4, written.AsSpan(512));
        written.Should().Equal(changed);

        byte[] Memory() => [.. Enumerable.Range(0, Length).Select(index => bus.Peek(address + (uint)index))];

        void Move(byte mode, byte command)
        {
            bus.Out(0x0C, 0);
            bus.Out(0x0B, mode);
            bus.Out(0x06, (byte)address);
            bus.Out(0x06, (byte)(address >> 8));
            bus.Out(0x82, (byte)(address >> 16));
            bus.Out(0x07, (Length - 1) & 0xFF);
            bus.Out(0x07, (Length - 1) >> 8);
            bus.Out(0x0A, 0x03);
            bus.Out(0x322, 0);
            bus.Out(0x323, 0x03);
            foreach (byte value in (byte[])[command, 0, 3, 0, 2, 5]) { bus.Out(0x320, value); }

            // 8259: OCW3, and then a read gives the requests.
            bus.Out(0x20, 0x0A);
            (bus.In(0x20) & 0x04).Should().Be(0);
            machine.Run(2_000_000);
            (bus.In(0x08) & 0x08).Should().Be(0x08, "the channel has counted all its bytes");
            (bus.In(0x20) & 0x04).Should().Be(0x04);
            bus.In(0x321).Should().Be(0x2F);
            bus.In(0x320).Should().Be(0);
            machine.Run(100);
            (bus.In(0x20) & 0x04).Should().Be(0);
        }
    }

    /// <summary>
    ///  A VGA in the SX's slot has its BIOS, its ports and its window beside the board's video, whose own addresses the
    ///  board gives up when port A0h turns it off. The first 1000's BIOS doesn't look where the card's is.
    /// </summary>
    [TestMethod]
    public void AVgaIsInASlot()
    {
        Tandy1000Machine machine = CreateWithVga(0xEB, 0xFE);
        Tandy1000Bus bus = machine.Bus;
        Vga vga = machine.Vga ?? throw new AssertFailedException("There is no VGA.");
        IMemoryInspection memory = machine;
        ((IMachine)machine).Video.Should().BeSameAs(vga);
        bus.Peek(Vga.BiosAddress).Should().Be(0x55);
        memory.KindAt(Vga.BiosAddress).Should().Be(MemoryKind.Rom);
        memory.KindAt(0xA0000).Should().Be(MemoryKind.None, "the card is off");

        bus.Out(0x46E8, 0x0E);
        VgaTests.SetMode(vga, "13");
        memory.KindAt(0xA0000).Should().Be(MemoryKind.Ram);
        bus.Poke(0xAFFFF, 0x5A);
        bus.Peek(0xAFFFF).Should().Be(0x5A);
        bus.In(0x3CC).Should().Be(vga.ReadPort(0x3CC));

        // The board's screen is at B8000h until port A0h turns it off, and the card's in a text mode after. The board
        // gives the status at 3DAh, but the card sees the read, after which its attribute controller expects an address.
        VgaTests.SetMode(vga, "03+");
        bus.In(0x3DA);
        bus.Out(0x3C0, 0x31);
        bus.In(0x3DA);
        bus.Out(0x3C0, 0x31);
        bus.Out(0x3C0, 0x2A);
        bus.In(0x3C1).Should().Be(0x2A);
        bus.Out(0xA0, 0x03);
        bus.Poke(0xB8000, 0x41);
        bus.Peek(0xB8000).Should().Be(0x41);
        vga.ReadMemory(0xB8000).Should().Be(0x41);

        machine.Reset();
        vga.IsEnabled.Should().BeFalse();

        Action first = () => _ = new Tandy1000Machine(
            VgaRoms([0xEB, 0xFE]),
            Tandy1000Model.Tandy1000,
            vgaMonitor: VgaMonitor.Color);

        first.Should().Throw<ArgumentException>();
        Create(Tandy1000Model.Tandy1000Sx, 0xEB, 0xFE).Vga.Should().BeNull();
    }

    /// <summary>
    ///  The card holds the CPU while it moves a byte, at each of the SX's speeds, so a program that reads its memory runs
    ///  slower than when the card is off and nothing answers there.
    /// </summary>
    /// <param name="speed">What port 62h has: bit 3 for the fast clock.</param>
    [TestMethod]
    [DataRow((byte)0x00)]
    [DataRow((byte)0x08)]
    public void AVgaHoldsTheCpu(byte speed)
    {
        // The clocks of a turn of the program, one to three of which are the card's.
        int clocks = 200_000 / Reads(isOn: false);
        (200_000d / Reads(isOn: true)).Should().BeInRange(clocks + 1, clocks + 3);

        int Reads(bool isOn)
        {
            // MOV AX,A000h; MOV DS,AX; then MOV AL,[0000h] and INC BX for good.
            Tandy1000Machine machine = CreateWithVga(0xB8, 0x00, 0xA0, 0x8E, 0xD8, 0xA0, 0x00, 0x00, 0x43, 0xEB, 0xFA);
            Vga vga = machine.Vga ?? throw new AssertFailedException("There is no VGA.");
            machine.Bus.Out(0x46E8, 0x0E);
            VgaTests.SetMode(vga, "12");
            if (!isOn) { machine.Bus.Out(0x46E8, 0x06); }
            machine.Bus.Out(0x62, speed);
            machine.Run(200_000);
            return machine.Processor.Registers.BX;
        }
    }

    /// <summary>
    ///  The card's vertical interrupt is on IRQ 2, which the hard disk card's shares.
    /// </summary>
    /// <param name="hasHardDiskCard">Whether the hard disk card is there too.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void AVgaInterrupts(bool hasHardDiskCard)
    {
        Tandy1000Machine machine = new(
            VgaRoms([0xEB, 0xFE], hasHardDiskCard),
            Tandy1000Model.Tandy1000Sx,
            Memory256K,
            vgaMonitor: VgaMonitor.Color);

        Tandy1000Bus bus = machine.Bus;
        Vga vga = machine.Vga ?? throw new AssertFailedException("There is no VGA.");
        bus.Out(0x46E8, 0x0E);
        VgaTests.SetMode(vga, "03+");

        // The controller remembers an edge: ICW1 to ICW4, and OCW3 for the requests.
        bus.Out(0x20, 0x13);
        bus.Out(0x21, 0x08);
        bus.Out(0x21, 0x09);
        bus.Out(0x20, 0x0A);
        machine.Run(200_000);
        (bus.In(0x20) & 0x04).Should().Be(0);
        bus.Out(0x3D4, 0x11);
        bus.Out(0x3D5, 0x0E);
        bus.Out(0x3D5, 0x1E);
        machine.Run(200_000);
        (bus.In(0x20) & 0x04).Should().Be(0x04);
    }

    private static Tandy1000Machine CreateWithVga(params ReadOnlySpan<byte> program) =>
        new(VgaRoms(program), Tandy1000Model.Tandy1000Sx, Memory256K, vgaMonitor: VgaMonitor.Color);

    // With a BIOS of the VGA's that is only a mark.
    private static Tandy1000Roms VgaRoms(ReadOnlySpan<byte> program, bool hasHardDiskCard = false)
    {
        Tandy1000Roms roms = Roms(program);
        byte[] vga = new byte[PcRoms.VgaBiosSize];
        vga[0] = 0x55;
        return new(roms.Bios.Span, roms.Characters.Span, hasHardDiskCard ? XtFixedDiskTests.Rom() : [], vga);
    }

    /// <summary>
    ///  A sector goes from the disk to memory and back by DMA channel 2, whose page is port 81h, and ends at the count.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="address">Where it goes, in the CPU's own memory or the video's.</param>
    [TestMethod]
    [DataRow(Tandy1000Model.Tandy1000, 0x1F080u)]
    [DataRow(Tandy1000Model.Tandy1000, 0x20100u)]
    [DataRow(Tandy1000Model.Tandy1000Sx, 0x1F080u)]
    [DataRow(Tandy1000Model.Tandy1000Sx, 0x20100u)]
    public void TheFloppyUsesDma(Tandy1000Model model, uint address)
    {
        const byte ToMemory = 0x46;
        const byte ToDisk = 0x4A;
        const byte Verify = 0x42;
        const byte OnDemand = 0x06;

        byte[] sectors = new byte[360 * 1024];
        for (int index = 0; index < 1024; index++) { sectors[index] = (byte)((index * 7) + (index >> 8)); }
        Tandy1000Machine machine = Create(model, 0xEB, 0xFE);
        Tandy1000Bus bus = machine.Bus;
        bus.Floppy.Insert(0, StDiskFormat.Read(sectors));
        bus.Out(0xA0, 0x02);
        bus.Out(0x3F2, 0x1C);
        machine.Run(6_000_000);
        for (int drive = 0; drive < 4; drive++)
        {
            Send(0x08);
            if (Results(1)[0] != 0x80) { Results(1); }
        }

        Send(0x03, 0xCF, 0x02);

        Move(ToMemory, 0xE6);
        Memory().Should().Equal(sectors[..512]);
        bus.Peek(address + 512).Should().Be(0);

        byte[] changed = [.. Enumerable.Range(0, 512).Select(index => (byte)(index ^ 0x5A))];
        for (uint index = 0; index < 512; index++) { bus.Poke(address + index, changed[index]); }
        Move(ToDisk, 0xC5);
        for (uint index = 0; index < 512; index++) { bus.Poke(address + index, 0); }
        Move(ToMemory, 0xE6);
        Memory().Should().Equal(changed);

        // The BIOS verifies a disk so: the bytes pass, and memory stays.
        for (uint index = 0; index < 512; index++) { bus.Poke(address + index, 0); }
        Move(Verify, 0xE6);
        Memory().Should().OnlyContain(value => value == 0);

        // Each request moves one byte also when the channel would take more.
        Move(OnDemand, 0xE6);
        Memory().Should().Equal(changed);

        byte[] Memory() => [.. Enumerable.Range(0, 512).Select(index => bus.Peek(address + (uint)index))];

        void Move(byte mode, byte command)
        {
            bus.Out(0x0C, 0);
            bus.Out(0x0B, mode);
            bus.Out(0x04, (byte)address);
            bus.Out(0x04, (byte)(address >> 8));
            bus.Out(0x81, (byte)(address >> 16));
            bus.Out(0x05, 0xFF);
            bus.Out(0x05, 0x01);
            bus.Out(0x0A, 0x02);
            Send(command, 0, 0, 0, 1, 2, 9, 0x2A, 0xFF);

            // It ends normally after the sector, which only the terminal count can do before the track's end.
            byte[] results = Results(7);
            (results[0] & 0xC0).Should().Be(0);
            results[1].Should().Be(0);
            (bus.In(0x08) & 0x04).Should().Be(0x04);
        }

        void Send(params ReadOnlySpan<byte> bytes)
        {
            foreach (byte value in bytes)
            {
                Wait(0x80);
                bus.Out(0x3F5, value);
            }
        }

        byte[] Results(int count)
        {
            byte[] results = new byte[count];
            for (int index = 0; index < count; index++)
            {
                Wait(0xC0);
                results[index] = bus.In(0x3F5);
            }

            return results;
        }

        void Wait(byte status)
        {
            for (int tries = 0; (bus.In(0x3F4) & 0xC0) != status; tries++)
            {
                tries.Should().BeLessThan(200_000);
                machine.Run(20);
            }
        }
    }
}
