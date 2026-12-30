// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.I8080;
using Retrocore.Machines.Altair;
using Retrocore.Machines.Imsai;
using Retrocore.Machines.S100;
using NativeAssembler = Retrocore.Assembler.Assembler;

namespace Retrocore.Tests;

/// <summary>
///  Tests the shared <see cref="IS100Card"/> and <see cref="IS100Bus"/> contracts for memory-only cards, I/O port
///  decoding and side-effect-free inspection, <c>POC*</c>/<c>RESET*</c> card reset, and 8080 <c>HOLD</c>/<c>HLDA</c>
///  DMA bursts.
/// </summary>
[TestClass]
public sealed partial class S100CardTests
{
    /// <summary>
    ///  A minimal memory-only <see cref="IS100Card"/> and <see cref="NorthStarController"/> inherit safe defaults for
    ///  ports, reset and <c>HOLD</c> DMA without editing existing memory-only implementations.
    /// </summary>
    [TestMethod]
    public void MemoryOnlyCardsInheritDefaultPortResetAndDmaMembers()
    {
        byte[] prom = new byte[NorthStarController.PromSize];
        prom[0x12] = 0xA5;
        NorthStarController northStar = new(prom, cpuHertz: 2_000_000);
        DefaultDmaBus bus = new();

        foreach (IS100Card card in (IS100Card[])[new MemoryOnlyCard(), northStar])
        {
            card.RequestsHold.Should().BeFalse();

            for (int port = 0; port <= byte.MaxValue; port++)
            {
                byte number = (byte)port;
                card.AnswersPort(number).Should().BeFalse();
                card.ReadPort(number).Should().Be(0xFF);
                card.PeekPort(number).Should().Be(0xFF);
                card.WritePort(number, 0x42);
            }

            card.Reset();
            card.StepDma(busReleased: false, bus);
            card.StepDma(busReleased: true, bus);
            card.RequestsHold.Should().BeFalse();
        }

        bus.ReadCalls.Should().Be(0);
        bus.WriteCalls.Should().Be(0);
        northStar.Read(0xE912).Should().Be(0xA5);
    }

    /// <summary>
    ///  <see cref="IS100Bus.ReadDma"/> defaults to <see cref="IBus{TAddress, TData}.Read"/> on buses without
    ///  <c>DBIN</c>-coupled state, and can be overridden so DMA reads do not advance CPU <c>DBIN</c> counters.
    /// </summary>
    [TestMethod]
    public void ReadDmaDefaultsToReadAndSeparatesCpuDbinWhenOverridden()
    {
        DefaultDmaBus defaultBus = new();
        IS100Bus asS100 = defaultBus;
        asS100.Deposit(0x0123, 0x5C);
        defaultBus.WriteCalls.Should().Be(1);
        asS100.ReadDma(0x0123).Should().Be(0x5C);
        defaultBus.ReadCalls.Should().Be(1);

        AltairBus altairBus = new AltairMachine(new()).Bus;
        ((IS100Bus)altairBus).Deposit(0x0040, 0x7E);
        ((IS100Bus)altairBus).ReadDma(0x0040).Should().Be(0x7E);

        ImsaiBus imsaiBus = new ImsaiMachine(new()).Bus;
        ((IS100Bus)imsaiBus).Deposit(0x0040, 0x3B);
        ((IS100Bus)imsaiBus).ReadDma(0x0040).Should().Be(0x3B);

        TestS100Bus customBus = new(new MemoryOnlyCard());
        customBus.Load(0x0200, [0x99]);
        customBus.ReadDma(0x0200).Should().Be(0x99);
        customBus.DmaReadCount.Should().Be(1);
        customBus.CpuReadCount.Should().Be(0);
    }

    /// <summary>
    ///  A port-addressed DMA card decodes <c>IN</c>/<c>OUT</c>, preserves latches on <see cref="IS100Card.PeekPort"/>,
    ///  asserts <c>HOLD</c> until the 8080 grants <c>HLDA</c>, transfers a multi-byte burst via
    ///  <see cref="IS100Bus.ReadDma"/> and <see cref="IS100Bus.Deposit"/>, and releases <c>HOLD</c> so the 8080
    ///  resumes exact instruction execution.
    /// </summary>
    [TestMethod]
    public void PortAndDmaCardRunsBurstUnderHoldAndProcessorResumesCleanly()
    {
        PortAndDmaCard card = new();
        TestS100Bus bus = new(card);
        I8080Processor<TestS100Bus> processor = new(bus, I8080Variant.I8080);

        ReadOnlySpan<byte> sourceBytes = [0xDE, 0xAD, 0xBE, 0xEF, 0x12, 0x34, 0x56, 0x78];
        bus.Load(0x0200, sourceBytes);

        // Program ports $F1..$F5, start the 8-byte DMA burst on $F0, then immediately sum the inverted destination
        // bytes at $0300..$0307, inspect an unmapped port ($20), read the card's status ($F0), and halt.
        byte[] program = Assemble("""
            .cpu I8080
                    .org 0
                    mvi a,$00
                    out $F1
                    mvi a,$02
                    out $F2
                    mvi a,$00
                    out $F3
                    mvi a,$03
                    out $F4
                    mvi a,8
                    out $F5
                    mvi a,1
                    out $F0
                    lxi h,$0300
                    mvi b,8
                    xra a
            Sum:    add m
                    inx h
                    dcr b
                    jnz Sum
                    sta $0400
                    in $20
                    sta $0401
                    hlt
            """);

        bus.Load(0x0000, program);

        int cyclesHeld = 0;
        for (int step = 0; step < 500 && !processor.IsWaiting; step++)
        {
            StepOneClock(processor, bus, card);
            if (processor.IsBusReleased) { cyclesHeld++; }
        }

        processor.IsWaiting.Should().BeTrue("the 8080 must resume after HOLD drops and reach HLT");
        card.RequestsHold.Should().BeFalse();
        card.StepsWaitingForGrant.Should().Be(3, "OUT $F0 ends on M3 T3; LXI H runs M1 T1/T2 before M1 T3 HLDA");
        card.BytesTransferred.Should().Be(sourceBytes.Length);
        cyclesHeld.Should().Be(sourceBytes.Length + 1, "8 DMA transfer states plus 1 trailing HLDA release state");
        bus.DmaReadCount.Should().Be(sourceBytes.Length);
        bus.DepositCount.Should().Be(sourceBytes.Length);

        byte expectedSum = 0;
        for (int index = 0; index < sourceBytes.Length; index++)
        {
            byte inverted = (byte)(sourceBytes[index] ^ 0xFF);
            bus.Peek((ushort)(0x0300 + index)).Should().Be(inverted);
            expectedSum = (byte)(expectedSum + inverted);
        }

        bus.Peek(0x0400).Should().Be(expectedSum, "the instruction right after OUT $F0 sees the completed DMA burst");
        bus.Peek(0x0401).Should().Be(0xFF, "unmapped ports still float to $FF");
        bus.PeekPort(0x20).Should().Be(0xFF);

        // PeekPort sees the completion latch without clearing it; ReadPort (IN $F0) reads and clears it.
        bus.PeekPort(PortAndDmaCard.CommandStatusPort).Should().Be(PortAndDmaCard.DoneLatchBit);
        bus.PeekPort(PortAndDmaCard.CommandStatusPort).Should().Be(PortAndDmaCard.DoneLatchBit);
        bus.In(PortAndDmaCard.CommandStatusPort).Should().Be(PortAndDmaCard.DoneLatchBit);
        bus.PeekPort(PortAndDmaCard.CommandStatusPort).Should().Be(0);
    }

    /// <summary>
    ///  <see cref="IS100Card.Reset"/> aborts an in-flight <c>HOLD</c> DMA request and clears card registers so the
    ///  8080 runs cleanly after system reset.
    /// </summary>
    [TestMethod]
    public void ResetClearsActiveDmaHoldAndAllowsProcessorToRestart()
    {
        PortAndDmaCard card = new();
        TestS100Bus bus = new(card);
        I8080Processor<TestS100Bus> processor = new(bus, I8080Variant.I8080);

        bus.Load(0x0000, Assemble("""
            .cpu I8080
                    .org 0
                    mvi a,$00
                    out $F1
                    mvi a,$02
                    out $F2
                    mvi a,$00
                    out $F3
                    mvi a,$03
                    out $F4
                    mvi a,6
                    out $F5
                    mvi a,1
                    out $F0
                    mvi a,$77
                    sta $0400
                    hlt
            """));

        bus.Load(0x0200, [0x10, 0x20, 0x30, 0x40, 0x50, 0x60]);

        // Step until HLDA is active and exactly 2 of the 6 DMA bytes have moved.
        for (int step = 0; step < 200 && card.BytesTransferred < 2; step++)
        {
            StepOneClock(processor, bus, card);
        }

        card.BytesTransferred.Should().Be(2);
        card.RequestsHold.Should().BeTrue();
        processor.IsBusReleased.Should().BeTrue();

        // System reset (POC* / RESET*) resets the card and processor together.
        card.Reset();
        card.RequestsHold.Should().BeFalse();
        card.PeekPort(PortAndDmaCard.LengthPort).Should().Be(0);
        card.PeekPort(PortAndDmaCard.CommandStatusPort).Should().Be(0);

        processor.Signals &= ~I8080Signals.Hold;
        processor.Reset();

        // Replace program at $0000 with a post-reset check and run to HLT; the remaining 4 bytes never transfer.
        bus.Load(0x0000, Assemble("""
            .cpu I8080
                    .org 0
                    mvi a,$42
                    sta $0402
                    hlt
            """));

        for (int step = 0; step < 100 && !processor.IsWaiting; step++)
        {
            StepOneClock(processor, bus, card);
        }

        processor.IsWaiting.Should().BeTrue();
        bus.Peek(0x0402).Should().Be(0x42);
        bus.DmaReadCount.Should().Be(2, "reset stopped the DMA burst after the first two bytes");
        bus.Peek(0x0300).Should().Be(0xEF);
        bus.Peek(0x0301).Should().Be(0xDF);
        bus.Peek(0x0302).Should().Be(0x00);
    }

    /// <summary>
    ///  When <c>HOLD</c> is sampled in <c>T2</c> of a CPU memory write cycle (<c>MOV M,A</c>), the 8080 keeps the bus
    ///  through <c>T2</c> and <c>T3</c> so the CPU's write commits before <c>HLDA</c> asserts on the state after
    ///  <c>T3</c> (Intel 98-153B Fig. 2-10), transfers the burst without incrementing CPU <c>DBIN</c> reads, and holds
    ///  <c>HLDA</c> for one trailing release state after <see cref="IS100Card.RequestsHold"/> drops.
    /// </summary>
    [TestMethod]
    public void WriteCycleHoldsOffHldaThroughT3BeforeGrantingDmaAndTrailingRelease()
    {
        PortAndDmaCard card = new();
        TestS100Bus bus = new(card);
        I8080Processor<TestS100Bus> processor = new(bus, I8080Variant.I8080);

        // LXI H,$0400 (10 states: 1..10), MVI A,$A5 (7 states: 11..17), MOV M,A (M1: 18..21, M2 Write: T1=22, T2=23,
        // T3=24), then LDA $0300 and HLT to verify resumed execution sees the DMA byte derived from MOV M,A's write.
        bus.Load(0x0000, Assemble("""
            .cpu I8080
                    .org 0
                    lxi h,$0400
                    mvi a,$A5
                    mov m,a
                    lda $0300
                    hlt
            """));

        // $0400 starts at $00 until MOV M,A writes $A5 on M2 T3; $0401..$0403 hold the rest of the 4-byte DMA source.
        bus.Load(0x0400, [0x00, 0x5A, 0x3C, 0xC3]);

        // Assert RequestsHold on tick 22 (end of MOV M,A's M2 T1) so HOLD is high entering M2 T2.
        card.ScheduleBurst(source: 0x0400, destination: 0x0300, length: 4, ticksUntilHold: 22);

        for (int state = 1; state <= 21; state++)
        {
            StepOneClock(processor, bus, card);
            card.RequestsHold.Should().BeFalse();
            processor.IsBusReleased.Should().BeFalse();
        }

        // State 22: MOV M,A M2 T1 puts write address $0400 out; card asserts RequestsHold for M2 T2 to sample.
        StepOneClock(processor, bus, card);
        processor.CycleCount.Should().Be(22);
        processor.IsAddressOut.Should().BeTrue();
        processor.AddressBus.Should().Be(0x0400);
        card.RequestsHold.Should().BeTrue();
        processor.IsBusReleased.Should().BeFalse();
        card.StepsWaitingForGrant.Should().Be(1);

        // State 23: MOV M,A M2 T2 samples and latches HOLD, but HLDA stays low during a write cycle.
        StepOneClock(processor, bus, card);
        processor.CycleCount.Should().Be(23);
        processor.IsBusReleased.Should().BeFalse();
        processor.IsHolding.Should().BeFalse();
        bus.CpuWriteCount.Should().Be(0);
        bus.Peek(0x0400).Should().Be(0x00);
        card.BytesTransferred.Should().Be(0);
        card.StepsWaitingForGrant.Should().Be(2);

        // State 24: MOV M,A M2 T3 commits $A5 to $0400 while still holding off HLDA through T3.
        StepOneClock(processor, bus, card);
        processor.CycleCount.Should().Be(24);
        processor.LastCycle.Operation.Should().Be(BusOperation.Write);
        processor.LastCycle.Address.Should().Be(0x0400);
        processor.LastCycle.Value.Should().Be(0xA5);
        processor.IsBusReleased.Should().BeFalse();
        processor.IsHolding.Should().BeFalse();
        bus.CpuWriteCount.Should().Be(1);
        bus.Peek(0x0400).Should().Be(0xA5);
        card.BytesTransferred.Should().Be(0);
        card.StepsWaitingForGrant.Should().Be(3);

        int cpuReadsBeforeDma = bus.CpuReadCount;

        // States 25..28: HLDA and Holding assert after T3; DMA reads the newly written $A5 first, then $5A, $3C, $C3.
        for (int dmaStep = 1; dmaStep <= 4; dmaStep++)
        {
            StepOneClock(processor, bus, card);
            processor.IsBusReleased.Should().BeTrue();
            processor.IsHolding.Should().BeTrue();
            card.BytesTransferred.Should().Be(dmaStep);
            bus.CpuReadCount.Should().Be(cpuReadsBeforeDma);
        }

        card.RequestsHold.Should().BeFalse("all 4 DMA bytes have transferred");
        card.StepsWaitingForGrant.Should().Be(3);
        bus.DmaReadCount.Should().Be(4);
        bus.DepositCount.Should().Be(4);
        bus.Peek(0x0300).Should().Be(0x5A, "$A5 written on M2 T3 was inverted by DMA to $5A");
        bus.Peek(0x0301).Should().Be(0xA5);
        bus.Peek(0x0302).Should().Be(0xC3);
        bus.Peek(0x0303).Should().Be(0x3C);

        // State 29: one trailing HLDA release state after RequestsHold drops.
        StepOneClock(processor, bus, card);
        processor.CycleCount.Should().Be(29);
        processor.IsBusReleased.Should().BeTrue();
        processor.IsHolding.Should().BeTrue();
        card.BytesTransferred.Should().Be(4);

        // State 30: HLDA drops and the 8080 begins fetching LDA $0300 (M1 T1 at $0006).
        StepOneClock(processor, bus, card);
        processor.CycleCount.Should().Be(30);
        processor.IsBusReleased.Should().BeFalse();
        processor.IsHolding.Should().BeFalse();
        processor.IsAddressOut.Should().BeTrue();
        processor.AddressBus.Should().Be(0x0006);

        // Finish LDA $0300 and HLT.
        for (int step = 0; step < 50 && !processor.IsWaiting; step++)
        {
            StepOneClock(processor, bus, card);
        }

        processor.IsWaiting.Should().BeTrue();
        processor.Registers.A.Should().Be(0x5A);
    }

    private static void StepOneClock(I8080Processor<TestS100Bus> processor, TestS100Bus bus, IS100Card card)
    {
        processor.StepCycle();
        card.Tick(processor.AddressBus, reading: false);
        if (card.RequestsHold || processor.IsBusReleased)
        {
            card.StepDma(processor.IsBusReleased, bus);
        }

        bool held = (processor.Signals & I8080Signals.Hold) != 0;
        if (held != card.RequestsHold)
        {
            processor.Signals = card.RequestsHold
                ? processor.Signals | I8080Signals.Hold
                : processor.Signals & ~I8080Signals.Hold;
        }
    }

    private static byte[] Assemble(string source)
    {
        AssemblyResult result = new NativeAssembler().Assemble(
            new AssemblySource(source, "s100-card.asm"),
            new AssemblyOptions(I8080Isa.Name, 0, 0x0100));

        result.Diagnostics.Should().BeEmpty();
        return result.Sections[0].Bytes.ToArray();
    }
}
