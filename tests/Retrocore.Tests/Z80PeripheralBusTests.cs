// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Z80;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Kaypro;
using Retrocore.Machines.Trs80;

namespace Retrocore.Tests;

/// <summary>
///  What the Model II's and Kaypro's peripherals see of the Z80's bus: RETI in its opcode fetches, and the Model II's
///  DMA taking the bus. These pin the machines' models, which docs/Trs80Model3And2.md compares with the chips'
///  manuals; where the manuals are silent, they are not evidence of what the chips do.
/// </summary>
[TestClass]
public sealed class Z80PeripheralBusTests
{
    /// <summary>
    ///  The machine ends a service on the fetch of 4D after a fetch of ED, whichever instructions they belong to,
    ///  while the CPU returns only for RETI and RETN. One return ends only the highest-priority service.
    /// </summary>
    /// <param name="hex">The instructions' bytes, at $0000.</param>
    /// <param name="instructions">The instructions to run.</param>
    /// <param name="returns">Whether the CPU returns, to $2000, setting IFF1 from IFF2.</param>
    /// <param name="ended">The services the machine ends.</param>
    /// <param name="a">A afterwards, from $11.</param>
    /// <param name="c">C afterwards, from $22.</param>
    /// <param name="l">L afterwards, from $0C.</param>
    /// <param name="memory">The byte at IX+0 afterwards, from $00.</param>
    [TestMethod]
    [DataRow("ED4D", 1, true, 1, 0x11, 0x22, 0x0C, 0x00)]
    [DataRow("ED45", 1, true, 0, 0x11, 0x22, 0x0C, 0x00)]
    [DataRow("ED5D", 1, true, 0, 0x11, 0x22, 0x0C, 0x00)]
    [DataRow("EDED4D", 2, false, 1, 0x11, 0x0C, 0x0C, 0x00)]
    [DataRow("CBED4D", 2, false, 1, 0x11, 0x2C, 0x2C, 0x00)]
    [DataRow("DDED4D", 1, true, 1, 0x11, 0x22, 0x0C, 0x00)]
    [DataRow("3EED4D", 2, false, 0, 0xED, 0x0C, 0x0C, 0x00)]
    [DataRow("DDCB00ED4D", 2, false, 0, 0x11, 0x20, 0x20, 0x20)]
    public void SeesRetiInOpcodeFetches(
        string hex, int instructions, bool returns, int ended, int a, int c, int l, int memory)
    {
        Trs80Model2Machine model2 = Model2();
        Run(
            "the Model II", model2.Processor, model2.StepCycle, model2.Bus.DaisyChain, model2.Bus.Write,
            model2.Bus.Read);

        KayproMachine kaypro = Kaypro();
        Run(
            "the Kaypro", kaypro.Processor, kaypro.StepCycle, kaypro.Bus.DaisyChain, kaypro.Bus.Write,
            kaypro.Bus.Read);

        void Run<TBus>(
            string name, Z80Processor<TBus> processor, Action step, Z80DaisyChain chain,
            Action<ushort, byte> write, Func<ushort, byte> read) where TBus : IBus<ushort, byte>, IPortBus<ushort, byte>
        {
            DaisyProbeDevice high = new() { InService = true };
            DaisyProbeDevice low = new() { InService = true };
            chain.Replace(0, high);
            chain.Replace(1, low);
            byte[] program = Convert.FromHexString(hex);
            for (int index = 0; index < program.Length; index++) { write((ushort)index, program[index]); }

            write(0x7000, 0x00);
            write(0x7001, 0x20);
            processor.Registers = new() { A = 0x11, C = 0x22, L = 0x0C, SP = 0x7000, IX = 0x6000, Iff2 = true };
            for (int instruction = 0; instruction < instructions; instruction++)
            {
                int before = high.Returns;
                FinishInstruction(processor, step, cycle =>
                {
                    if (high.Returns == before) { return; }
                    cycle.IsOpcodeFetch.Should().BeTrue("{0} ends a service on an opcode fetch", name);
                    cycle.Operation.Should().Be(BusOperation.Read, "{0} ends a service on a memory read", name);
                    cycle.Value.Should().Be(0x4D, "{0} ends a service on the fetch of 4D", name);
                    before = high.Returns;
                });
            }

            Z80Registers registers = processor.Registers;
            registers.SP.Should().Be(returns ? (ushort)0x7002 : (ushort)0x7000, "{0}'s Z80 pops for a return", name);
            registers.PC.Should().Be(returns ? (ushort)0x2000 : (ushort)program.Length, "{0}'s Z80 ran it", name);
            registers.Iff1.Should().Be(returns, "{0}'s Z80 sets IFF1 from IFF2 for RETI and RETN", name);
            registers.A.Should().Be((byte)a, "{0}'s Z80 ran the instructions", name);
            registers.C.Should().Be((byte)c, "{0}'s Z80 ran the instructions", name);
            registers.L.Should().Be((byte)l, "{0}'s Z80 ran the instructions", name);
            read(0x6000).Should().Be((byte)memory, "{0}'s Z80 ran the instructions", name);
            high.Returns.Should().Be(ended, "{0}'s snooper pairs a fetch of ED with the next opcode fetch", name);
            low.InService.Should().BeTrue("{0} ends only the highest-priority service", name);
        }
    }

    /// <summary>
    ///  An interrupt's acknowledgment is an M1 cycle, which the core marks as an opcode fetch, but not a memory read,
    ///  so even with vector $4D it ends no service: the machine tells them apart by the cycle's operation. An ED
    ///  fetched before it still pairs with the handler's first opcode, which here is 4D, and ends the new service.
    /// </summary>
    [TestMethod]
    public void AcknowledgmentIsNotAnOpcodeRead()
    {
        Trs80Model2Machine model2 = Model2();
        RunAcknowledgment("the Model II", model2.Processor, model2.StepCycle, model2.Bus.DaisyChain, model2.Bus.Write);
        KayproMachine kaypro = Kaypro();
        RunAcknowledgment("the Kaypro", kaypro.Processor, kaypro.StepCycle, kaypro.Bus.DaisyChain, kaypro.Bus.Write);
    }

    private static void RunAcknowledgment<TBus>(
        string name, Z80Processor<TBus> processor, Action step, Z80DaisyChain chain, Action<ushort, byte> write)
        where TBus : IBus<ushort, byte>, IPortBus<ushort, byte>
    {
        DaisyProbeDevice high = new();
        DaisyProbeDevice low = new() { InService = true };
        chain.Replace(0, high);
        chain.Replace(1, low);

        // ED ED is one instruction, so the interrupt follows an opcode fetch of ED; mode 1 ignores the odd vector.
        write(0, 0xED);
        write(1, 0xED);
        write(0x38, 0x4D);
        processor.Registers = new() { C = 0x22, L = 0x0C, SP = 0x7000, InterruptMode = 1, Iff1 = true, Iff2 = true };
        FinishInstruction(processor, step, _ => { });
        high.Pending = true;
        int acknowledgments = 0;
        FinishInstruction(processor, step, cycle =>
        {
            if (cycle.Operation != BusOperation.InterruptAcknowledge) { return; }
            acknowledgments++;
            cycle.IsOpcodeFetch.Should().BeTrue("{0}'s Z80 marks the acknowledgment's M1 cycle", name);
            cycle.Value.Should().Be(0x4D, "{0} acknowledges with the probe's vector", name);
            high.InService.Should().BeTrue("{0} starts the service at the acknowledgment", name);
            high.Returns.Should().Be(0, "{0} does not take the vector for an opcode", name);
        });

        acknowledgments.Should().Be(1, "{0} acknowledges the interrupt once", name);
        processor.Registers.PC.Should().Be(0x38, "{0}'s Z80 takes a mode 1 interrupt at $0038", name);
        high.Returns.Should().Be(0, "{0} ends no service at the acknowledgment", name);

        FinishInstruction(processor, step, _ => { });
        processor.Registers.PC.Should().Be(0x39, "{0}'s Z80 ran the handler's LD C,L", name);
        processor.Registers.C.Should().Be(0x0C, "{0}'s Z80 ran the handler's LD C,L", name);
        processor.Registers.SP.Should().Be(0x6FFE, "{0}'s Z80 does not return for LD C,L", name);
        high.Returns.Should().Be(1, "{0}'s snooper pairs the fetch of ED before the interrupt with the 4D", name);
        low.InService.Should().BeTrue("{0} ends only the highest-priority service", name);
    }

    /// <summary>
    ///  The Model II's DMA takes the bus at the end of the Z80's machine cycle, starts its first cycle on the third
    ///  T-state after the one in which BUSACK answers, reads and writes in cycles of three T-states and gives the bus back: in
    ///  byte mode after each byte, with a machine cycle of the Z80's between, and in continuous and burst mode after the
    ///  block (Zilog's Z80 CPU Peripherals User Manual, UM008101-0601, Figures 61 and 65 to 67). BUSREQ ends in the last
    ///  T-state of a byte in byte mode, and in the one after the block in the others.
    /// </summary>
    /// <param name="wr4">WR4 in byte ($8D), continuous ($AD) or burst ($CD) mode; port B's address follows.</param>
    /// <param name="second">The T-state the second byte is written in.</param>
    /// <param name="fetches">The T-states of the Z80's opcode reads, the last the first after the block.</param>
    [TestMethod]
    [DataRow(0x8D, 28, new int[] { 3, 18, 33 })]
    [DataRow(0xAD, 19, new int[] { 3, 25 })]
    [DataRow(0xCD, 19, new int[] { 3, 25 })]
    public void DmaTakesTheBus(int wr4, int second, int[] fetches)
    {
        Trs80Model2Machine machine = Model2();
        Trs80Model2Bus bus = machine.Bus;
        bus.Write(0x2100, 0xA5);
        bus.Write(0x2101, 0x5A);

        // Reset; A to B, port A $2100, length 1 (two bytes); A and B memory, incrementing; the mode, port B $3000;
        // RDY active low, stopping at the end; load; enable. The disk controller has no request, so RDY is low.
        foreach (byte value in (byte[])[
            0xC3, 0x7D, 0x00, 0x21, 0x01, 0x00, 0x14, 0x10, (byte)wr4, 0x00, 0x30, 0x92, 0xCF, 0x87])
        {
            bus.Out(0xF8, value);
        }

        List<int> reads = [];
        for (int state = 1; state <= fetches[^1]; state++)
        {
            machine.StepCycle();
            if (machine.LastCycle is { IsOpcodeFetch: true, Operation: BusOperation.Read }) { reads.Add(state); }
            bus.Read(0x3000).Should().Be(state >= 13 ? (byte)0xA5 : (byte)0, "at T-state {0}", state);
            bus.Read(0x3001).Should().Be(state >= second ? (byte)0x5A : (byte)0, "at T-state {0}", state);
        }

        reads.Should().Equal(fetches, "each fetch reads in its third T-state, after the board's wait state");
        bus.Dma.Enabled.Should().BeFalse("the block ended");
        machine.Processor.CycleCount.Should().Be((ulong)fetches[^1]);
    }

    /// <summary>
    ///  RDY is looked at in each byte's last clock: when it is inactive, burst mode gives up the bus and continuous mode
    ///  waits with it (UM008101-0601, Figures 69, 71 and 72). A cycle has as many clocks as its port's timing byte gives,
    ///  or a memory cycle three and an I/O cycle four.
    /// </summary>
    /// <param name="wr4">WR4 in continuous ($AD) or burst ($CD) mode; port B's address follows.</param>
    /// <param name="timing">Both ports' timing byte, or -1 for none.</param>
    /// <param name="clocks">The clocks of a byte from port B, I/O, to port A, memory.</param>
    [TestMethod]
    [DataRow(0xAD, -1, 7)]
    [DataRow(0xCD, -1, 7)]
    [DataRow(0xCD, 0xCC, 8)]
    [DataRow(0xCD, 0xCD, 6)]
    [DataRow(0xCD, 0xCE, 4)]
    public void DmaFollowsReadyAndItsTiming(int wr4, int timing, int clocks)
    {
        int written = 0;
        Z80Dma dma = new(_ => 0, (_, _) => written++, _ => 0x42, (_, _) => { });
        List<byte> program = [0xC3, 0x79, 0x00, 0x20, 0x07, 0x00];
        program.AddRange(timing < 0 ? [0x14, 0x28] : [0x54, (byte)timing, 0x68, (byte)timing]);
        program.AddRange([(byte)wr4, 0xE7, 0x00, 0x9A, 0xCF, 0x87]);
        foreach (byte value in program) { dma.Write(value); }

        dma.Tick(busAcknowledged: false);
        dma.BusRequest.Should().BeFalse("RDY is inactive");
        dma.Ready = true;
        dma.Tick(busAcknowledged: false);
        dma.BusRequest.Should().BeFalse("BUSREQ follows RDY a clock later");
        dma.Tick(busAcknowledged: false);
        dma.BusRequest.Should().BeTrue();

        // BUSACK, and three clocks; then two bytes, RDY going inactive in the second.
        for (int clock = 0; clock < 4; clock++) { dma.Tick(busAcknowledged: true); }
        for (int clock = 0; clock < (2 * clocks) - 1; clock++) { dma.Tick(busAcknowledged: true); }
        written.Should().Be(2, "a byte is written in the clock before its cycle's last");
        dma.Ready = false;
        dma.Tick(busAcknowledged: true);
        dma.BusRequest.Should().BeTrue();
        dma.Tick(busAcknowledged: true);
        bool continuous = wr4 == 0xAD;
        dma.BusRequest.Should().Be(continuous, "only continuous mode keeps the bus");
        for (int clock = 0; clock < 20; clock++) { dma.Tick(continuous); }
        written.Should().Be(2);
        dma.BusRequest.Should().Be(continuous);
        dma.Counter.Should().Be(2);
    }

    /// <summary>
    ///  The DMA asks for no bus while the CPU services its interrupt, though the program enables the next block (UM008101-0601,
    ///  the DMA's bus requests: the Interrupt Under Service latch prevents them).
    /// </summary>
    [TestMethod]
    public void DmaAsksForNoBusWhileItsInterruptIsServiced()
    {
        int written = 0;
        Z80Dma dma = new(_ => 0, (_, _) => written++, _ => 0x42, (_, _) => { });

        // B, I/O, to A, memory, two bytes, in burst mode, RDY active high, interrupting at the end of the block with vector
        // $A8, and WR3 enabling interrupts.
        foreach (byte value in (byte[])[
            0xC3, 0x79, 0x00, 0x20, 0x01, 0x00, 0x14, 0x28, 0xA0, 0xDD, 0xE7, 0x00, 0x12, 0xA8, 0x9A, 0xCF, 0x87])
        {
            dma.Write(value);
        }

        dma.Ready = true;
        for (int clock = 0; clock < 100; clock++) { dma.Tick(dma.BusRequest); }
        written.Should().Be(2);
        IZ80DaisyDevice device = dma;
        device.PollInterrupt().Should().BeGreaterThanOrEqualTo(0, "the block ended");
        device.Acknowledge();

        dma.Write(0xCF);
        dma.Write(0x87);
        for (int clock = 0; clock < 20; clock++) { dma.Tick(busAcknowledged: false); }
        dma.BusRequest.Should().BeFalse("the interrupt is under service");
        device.ReturnFromInterrupt();
        for (int clock = 0; clock < 2; clock++) { dma.Tick(busAcknowledged: false); }
        dma.BusRequest.Should().BeTrue();
    }

    /// <summary>
    ///  Giving up the bus ends force ready, so in byte mode it moves one byte (UM008101-0601, Force Ready).
    /// </summary>
    [TestMethod]
    public void DmaForceReadyMovesOneByteInByteMode()
    {
        Trs80Model2Machine machine = Model2();
        Z80Dma dma = machine.Bus.Dma;

        // A to B, port A $1000, length 5, both memory, incrementing, byte mode, port B $3000; RDY active high, which the
        // disk controller doesn't give; load; force ready; enable.
        foreach (byte value in (byte[])[
            0xC3, 0x7D, 0x00, 0x10, 0x05, 0x00, 0x14, 0x10, 0x8D, 0x00, 0x30, 0x9A, 0xCF, 0xB3, 0x87])
        {
            machine.Bus.Out(0xF8, value);
        }

        for (int tick = 0; tick < 100; tick++) { machine.Bus.Tick(); }
        dma.Counter.Should().Be(1);
        dma.Enabled.Should().BeTrue();
        machine.Bus.Out(0xF8, 0xB3);
        for (int tick = 0; tick < 100; tick++) { machine.Bus.Tick(); }
        dma.Counter.Should().Be(2);
    }

    /// <summary>
    ///  A block moves one byte more than its length, and a length of 0 moves 2^16 + 1 (Zilog's Z80 CPU Peripherals
    ///  User Manual, UM008101-0601, the DMA's Block Length, after Figure 40). At the end, the byte counter reads the
    ///  length, the source's address counter is past the last byte read and the destination's at the last byte
    ///  written (Table 11, a sequential transfer).
    /// </summary>
    /// <param name="length">The programmed block length.</param>
    /// <param name="moved">The bytes the block moves.</param>
    [TestMethod]
    [DataRow(1, 2)]
    [DataRow(0x80, 0x81)]
    [DataRow(0, 0x10001)]
    public void DmaBlockLengthCountsAsZilogsDoes(int length, int moved)
    {
        Trs80Model2Machine machine = Model2();
        Z80Dma dma = machine.Bus.Dma;

        // Reset; A to B, port A $1000, the length; A memory, incrementing; B memory, fixed; burst mode, port B $0800;
        // RDY active low, stopping at the end; load; force ready; enable.
        foreach (byte value in (byte[])[
            0xC3, 0x7D, 0x00, 0x10, (byte)length, (byte)(length >> 8), 0x14, 0x20, 0xCD, 0x00, 0x08, 0x92, 0xCF, 0xB3,
            0x87])
        {
            machine.Bus.Out(0xF8, value);
        }

        int ticks = 0;
        while (dma.Enabled && ticks < 0x70000)
        {
            machine.Bus.Tick();
            ticks++;
        }

        dma.Enabled.Should().BeFalse("the block ended");
        dma.Counter.Should().Be(length);
        dma.AddressA.Should().Be((ushort)(0x1000 + moved), "the source counts every byte it read");
        dma.AddressB.Should().Be(0x0800, "the destination is fixed");
        ticks.Should().Be(6 + (6 * moved), "BUSREQ and BUSACK take six clocks, and a byte's read and write three each");

        // Read back the status, the byte counter and port A's address.
        machine.Bus.Out(0xF8, 0xBB);
        machine.Bus.Out(0xF8, 0x1F);
        machine.Bus.Out(0xF8, 0xA7);
        byte status = machine.Bus.In(0xF8);
        (status & 0x20).Should().Be(0, "bit 5 clear: the end of a block");
        (machine.Bus.In(0xF8) | (machine.Bus.In(0xF8) << 8)).Should().Be(length);
        (machine.Bus.In(0xF8) | (machine.Bus.In(0xF8) << 8)).Should().Be((ushort)(0x1000 + moved));
    }

    /// <summary>
    ///  With both ports incrementing, the destination's address counter ends at the last byte written, one less than
    ///  the source's past the last byte read (Table 11), and Continue goes on from there.
    /// </summary>
    [TestMethod]
    public void DmaDestinationEndsAtTheLastByteWritten()
    {
        Trs80Model2Machine machine = Model2();
        Z80Dma dma = machine.Bus.Dma;
        for (int index = 0; index < 6; index++)
        {
            machine.Bus.Write((ushort)(0x1000 + index), (byte)(0x11 * (index + 1)));
        }

        // A to B, port A $1000, length 2 (three bytes), both incrementing, port B $3000.
        foreach (byte value in (byte[])[
            0xC3, 0x7D, 0x00, 0x10, 0x02, 0x00, 0x14, 0x10, 0xCD, 0x00, 0x30, 0x92, 0xCF, 0xB3, 0x87])
        {
            machine.Bus.Out(0xF8, value);
        }

        for (int tick = 0; tick < 500 && dma.Enabled; tick++) { machine.Bus.Tick(); }

        dma.Enabled.Should().BeFalse();
        dma.AddressA.Should().Be(0x1003);
        dma.AddressB.Should().Be(0x3002);
        dma.Counter.Should().Be(2);

        // Continue clears the byte counter and keeps the addresses; the next byte goes after the last one written.
        machine.Bus.Out(0xF8, 0xD3);
        machine.Bus.Out(0xF8, 0x87);
        for (int tick = 0; tick < 500 && dma.Enabled; tick++) { machine.Bus.Tick(); }

        for (int index = 0; index < 6; index++)
        {
            machine.Bus.Read((ushort)(0x3000 + index)).Should().Be((byte)(0x11 * (index + 1)));
        }

        machine.Bus.Read(0x3006).Should().Be(0);
    }

    /// <summary>
    ///  B to A with both ports counting down: the source, port B, ends past the last byte read and the destination,
    ///  port A, at the last byte written (Table 11), as the read-back gives them, and Continue goes on from there.
    /// </summary>
    [TestMethod]
    public void DmaCountsDownFromBToA()
    {
        Trs80Model2Machine machine = Model2();
        Z80Dma dma = machine.Bus.Dma;
        for (int index = 0; index < 6; index++)
        {
            machine.Bus.Write((ushort)(0x3000 - index), (byte)(0x11 * (index + 1)));
        }

        // B to A, port A $2000, length 2 (three bytes); A and B memory, decrementing; burst mode, port B $3000.
        foreach (byte value in (byte[])[
            0xC3, 0x79, 0x00, 0x20, 0x02, 0x00, 0x04, 0x00, 0xCD, 0x00, 0x30, 0x92, 0xCF, 0xB3, 0x87])
        {
            machine.Bus.Out(0xF8, value);
        }

        for (int tick = 0; tick < 500 && dma.Enabled; tick++) { machine.Bus.Tick(); }

        dma.Enabled.Should().BeFalse();
        dma.AddressB.Should().Be(0x2FFD, "the source steps after each of its three reads");
        dma.AddressA.Should().Be(0x1FFE, "the destination is at the last byte written");

        // Read back the status, the byte counter and both ports' addresses.
        machine.Bus.Out(0xF8, 0xBB);
        machine.Bus.Out(0xF8, 0x7F);
        machine.Bus.Out(0xF8, 0xA7);
        (machine.Bus.In(0xF8) & 0x20).Should().Be(0, "bit 5 clear: the end of a block");
        (machine.Bus.In(0xF8) | (machine.Bus.In(0xF8) << 8)).Should().Be(2);
        (machine.Bus.In(0xF8) | (machine.Bus.In(0xF8) << 8)).Should().Be(0x1FFE);
        (machine.Bus.In(0xF8) | (machine.Bus.In(0xF8) << 8)).Should().Be(0x2FFD);

        machine.Bus.Out(0xF8, 0xD3);
        dma.Counter.Should().Be(0, "Continue clears the byte counter");
        machine.Bus.Out(0xF8, 0x87);
        for (int tick = 0; tick < 500 && dma.Enabled; tick++) { machine.Bus.Tick(); }

        for (int index = 0; index < 6; index++)
        {
            machine.Bus.Read((ushort)(0x2000 - index)).Should().Be((byte)(0x11 * (index + 1)));
        }

        machine.Bus.Read(0x1FFA).Should().Be(0);
        dma.AddressA.Should().Be(0x1FFB);
        dma.AddressB.Should().Be(0x2FFA);
    }

    /// <summary>
    ///  A search reads the source and writes nothing to the destination (Zilog's Z80 CPU Peripherals User Manual,
    ///  UM008101-0601, the search class, page 59). TRSDOS on the Model II checks a sector it has written by reading it
    ///  back this way, with port A its own code, a mask of <c>$FF</c> and no stop on match; while the DMA wrote it, the
    ///  read-back overwrote TRSDOS's seek routine and its <c>COPY</c> stopped with <c>ERROR 128</c>.
    /// </summary>
    [TestMethod]
    public void DmaSearchWritesNothing()
    {
        Trs80Model2Machine machine = Model2();
        Z80Dma dma = machine.Bus.Dma;
        for (int index = 0; index < 4; index++)
        {
            machine.Bus.Write((ushort)(0x2000 + index), 0xC9);
            machine.Bus.Write((ushort)(0x3000 + index), (byte)(0x11 * (index + 1)));
        }

        // Search only, B to A, port A $2000, length 3 (four bytes); A memory, incrementing; B memory, incrementing;
        // mask $FF and match $FF, as TRSDOS gives them; burst mode, port B $3000; RDY active low; load; force ready;
        // enable.
        foreach (byte value in (byte[])[
            0xC3, 0x7A, 0x00, 0x20, 0x03, 0x00, 0x14, 0x10, 0x98, 0xFF, 0xFF, 0xCD, 0x00, 0x30, 0x92, 0xCF, 0xB3,
            0x87])
        {
            machine.Bus.Out(0xF8, value);
        }

        for (int tick = 0; tick < 500 && dma.Enabled; tick++) { machine.Bus.Tick(); }

        dma.Enabled.Should().BeFalse("the block ended");
        dma.Counter.Should().Be(3);
        dma.AddressB.Should().Be(0x3004, "the source read all four bytes");
        for (int index = 0; index < 4; index++)
        {
            machine.Bus.Read((ushort)(0x2000 + index)).Should().Be(0xC9, "a search writes nothing");
        }

        machine.Bus.Out(0xF8, 0xBF);
        byte status = machine.Bus.In(0xF8);
        (status & 0x10).Should().Be(0, "bit 4 clear: a byte matched, as a mask of $FF compares no bits");
        (status & 0x20).Should().Be(0, "bit 5 clear: the end of a block");

        // Load sets bit 5 and keeps bit 4, the match: only a reset or Reinitialize Status Byte sets bit 4 again.
        machine.Bus.Out(0xF8, 0xCF);
        machine.Bus.Out(0xF8, 0xBF);
        status = machine.Bus.In(0xF8);
        (status & 0x30).Should().Be(0x20, "Load keeps the match");
        machine.Bus.Out(0xF8, 0x8B);
        machine.Bus.Out(0xF8, 0xBF);
        (machine.Bus.In(0xF8) & 0x30).Should().Be(0x30, "Reinitialize Status Byte clears it");
    }

    /// <summary>
    ///  A search and transfer copies each byte and compares it with the match byte, ignoring the bits the mask sets;
    ///  with stop on match it stops after the byte that matches, before the end of the block, and interrupts on the
    ///  match with bits 1-2 of a status-affected vector 01 (UM008101-0601, Write Register 3, Figure 43, and Write
    ///  Register 4's interrupt control byte, Figure 44).
    /// </summary>
    [TestMethod]
    public void DmaSearchStopsOnMatch()
    {
        Trs80Model2Machine machine = Model2();
        Z80Dma dma = machine.Bus.Dma;
        for (int index = 0; index < 6; index++)
        {
            machine.Bus.Write((ushort)(0x1000 + index), (byte)(0x10 * (index + 1)));
        }

        // Search and transfer, A to B, port A $1000, length 5 (six bytes); both memory, incrementing; stop on match,
        // mask $0F and match $35, which $30 matches in its high bits; burst mode, port B $3000, interrupting on a match
        // and at the end of a block with vector $A8, status affecting it; RDY active low; load; force ready; enable
        // interrupts; enable.
        foreach (byte value in (byte[])[
            0xC3, 0x7F, 0x00, 0x10, 0x05, 0x00, 0x14, 0x10, 0x9C, 0x0F, 0x35, 0xDD, 0x00, 0x30, 0x33, 0xA8, 0x92, 0xCF,
            0xB3, 0xAB, 0x87])
        {
            machine.Bus.Out(0xF8, value);
        }

        for (int tick = 0; tick < 500 && dma.Enabled; tick++) { machine.Bus.Tick(); }

        dma.Enabled.Should().BeFalse("the match stopped it");
        dma.AddressA.Should().Be(0x1003, "it read three bytes");
        dma.Counter.Should().Be(2, "the byte that matched does not count (Table 12)");
        machine.Bus.Read(0x3002).Should().Be(0x30, "the byte that matched was copied");
        machine.Bus.Read(0x3003).Should().Be(0, "nothing after it was");
        dma.PendingVector.Should().Be(0xAA, "bits 1-2 are 01, a match");

        machine.Bus.Out(0xF8, 0xBF);
        byte status = machine.Bus.In(0xF8);
        (status & 0x10).Should().Be(0, "bit 4 clear: a byte matched");
        (status & 0x20).Should().NotBe(0, "bit 5 set: the block did not end");
    }

    /// <summary>
    ///  A search that interrupts on a match but does not stop on one interrupts when the block ends, with bits 1-2 of a
    ///  status-affected vector 01 (UM008101-0601, Write Register 4's interrupt control byte, Figure 44).
    /// </summary>
    [TestMethod]
    public void DmaMatchInterruptsAtTheEndOfTheBlock()
    {
        Trs80Model2Machine machine = Model2();
        Z80Dma dma = machine.Bus.Dma;
        machine.Bus.Write(0x1001, 0x5A);

        // Search only, A to B, port A $1000, length 3 (four bytes); A memory, incrementing; B memory, fixed; match
        // $5A, comparing every bit, with WR3's bit 5 enabling interrupts; burst mode, port B $3000, interrupting on a
        // match with vector $A8, status affecting it; RDY active low; load; force ready; enable.
        foreach (byte value in (byte[])[
            0xC3, 0x7E, 0x00, 0x10, 0x03, 0x00, 0x14, 0x20, 0xB8, 0x00, 0x5A, 0xDD, 0x00, 0x30, 0x31, 0xA8, 0x92, 0xCF,
            0xB3, 0x87])
        {
            machine.Bus.Out(0xF8, value);
        }

        for (int tick = 0; tick < 12; tick++) { machine.Bus.Tick(); }
        dma.AddressA.Should().Be(0x1002, "the second byte, which matched, was read");
        dma.PendingVector.Should().BeNull("the match did not stop the search");

        for (int tick = 0; tick < 500 && dma.Enabled; tick++) { machine.Bus.Tick(); }

        dma.Enabled.Should().BeFalse("the block ended");
        dma.Counter.Should().Be(3);
        dma.PendingVector.Should().Be(0xAA, "bits 1-2 are 01, a match");
    }

    /// <summary>
    ///  Reinitialize Status Byte and Reset forget a match: a search stopped on one with interrupts off, then resumed
    ///  after <c>$8B</c>, or after <c>$C3</c> and force ready again, interrupts at the end of the block with bits 1-2
    ///  10, the end of the block alone.
    /// </summary>
    /// <param name="reset">Whether Reset, rather than Reinitialize Status Byte, comes between.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void DmaReinitializedStatusForgetsTheMatch(bool reset)
    {
        Trs80Model2Machine machine = Model2();
        Z80Dma dma = machine.Bus.Dma;
        machine.Bus.Write(0x1001, 0x5A);

        // Search only, A to B, port A $1000, length 3; A memory, incrementing; B memory, fixed; stop on match $5A;
        // port B $3000, interrupting on a match and at the end of a block with vector $A8, status affecting it; RDY
        // active low; load; force ready; enable, with interrupts off.
        foreach (byte value in (byte[])[
            0xC3, 0x7E, 0x00, 0x10, 0x03, 0x00, 0x14, 0x20, 0x9C, 0x00, 0x5A, 0xDD, 0x00, 0x30, 0x33, 0xA8, 0x92, 0xCF,
            0xB3, 0x87])
        {
            machine.Bus.Out(0xF8, value);
        }

        for (int tick = 0; tick < 500 && dma.Enabled; tick++) { machine.Bus.Tick(); }

        dma.AddressA.Should().Be(0x1002, "the match stopped it");
        dma.Counter.Should().Be(2, "a search only counts the byte that matched (Table 12)");
        dma.PendingVector.Should().BeNull("interrupts are off");

        // Reinitialize the status byte, or reset and force ready, enable interrupts and go on to the end of the block.
        foreach (byte value in reset ? (byte[])[0xC3, 0xB3, 0xAB, 0x87] : [0x8B, 0xAB, 0x87])
        {
            machine.Bus.Out(0xF8, value);
        }

        for (int tick = 0; tick < 500 && dma.Enabled; tick++) { machine.Bus.Tick(); }

        dma.Enabled.Should().BeFalse("the block ended");
        dma.PendingVector.Should().Be(0xAC, "bits 1-2 are 10: the block ended, and no byte matched since");
    }

    /// <summary>
    ///  With auto restart, the end of a block starts the next and leaves the status byte's bit 5 set, showing no end of
    ///  a block, as the manual says of Auto Restart (UM008101-0601, the Interrupts section).
    /// </summary>
    [TestMethod]
    public void DmaAutoRestartLeavesTheEndOfBlockBitSet()
    {
        Trs80Model2Machine machine = Model2();
        Z80Dma dma = machine.Bus.Dma;

        // A to B, port A $1000, length 1 (two bytes), both memory, incrementing, port B $3000; RDY active low with
        // auto restart; load; force ready; enable.
        foreach (byte value in (byte[])[
            0xC3, 0x7D, 0x00, 0x10, 0x01, 0x00, 0x14, 0x10, 0xCD, 0x00, 0x30, 0xB2, 0xCF, 0xB3, 0x87])
        {
            machine.Bus.Out(0xF8, value);
        }

        for (int tick = 0; tick < 18; tick++) { machine.Bus.Tick(); }

        dma.Enabled.Should().BeTrue("the block restarted");
        dma.AddressA.Should().Be(0x1000, "the restart loaded port A's address again");
        machine.Bus.Out(0xF8, 0xBF);
        (machine.Bus.In(0xF8) & 0x20).Should().NotBe(0, "bit 5 stays set across an auto restart");
    }

    private static void FinishInstruction<TBus>(
        Z80Processor<TBus> processor, Action step, Action<ProcessorCycle> observe)
        where TBus : IBus<ushort, byte>, IPortBus<ushort, byte>
    {
        for (int cycle = 0; cycle < 64; cycle++)
        {
            step();
            observe(processor.LastCycle);
            if (processor.IsInstructionBoundary) { return; }
        }

        Assert.Fail("The instruction did not finish within 64 T-states.");
    }

    private static KayproMachine Kaypro()
    {
        KayproMachine machine = new(new(new byte[KayproRoms.MonitorSize], new byte[KayproRoms.CharacterGeneratorSize]));
        machine.Bus.BankRomOut();
        return machine;
    }

    private static Trs80Model2Machine Model2()
    {
        Trs80Model2Machine machine = new(new(), new(
            new byte[Trs80Model2Roms.BootSize], new byte[Trs80Model2Roms.CharacterGeneratorSize]));

        machine.Bus.Out(0xF9, 0);
        return machine;
    }
}
