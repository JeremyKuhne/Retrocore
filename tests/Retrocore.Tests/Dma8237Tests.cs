// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  The Intel 8237A by its data sheet's text and timing diagrams (Microprocessors and Peripherals Handbook, 1983).
/// </summary>
[TestClass]
public class Dma8237Tests
{
    private const byte ToMemory = 0x04;
    private const byte ToDevice = 0x08;
    private const byte Autoinitialize = 0x10;
    private const byte Decrement = 0x20;
    private const byte Single = 0x40;
    private const byte Block = 0x80;
    private const byte Cascade = 0xC0;

    private static Dma8237 Create(int channel, byte mode, ushort address, ushort count, byte command = 0)
    {
        Dma8237 dma = new();
        dma.Write(8, command);
        Program(dma, channel, mode, address, count);
        return dma;
    }

    private static void Program(Dma8237 dma, int channel, byte mode, ushort address, ushort count)
    {
        dma.Write(0x0C, 0);
        dma.Write(channel * 2, (byte)address);
        dma.Write(channel * 2, (byte)(address >> 8));
        dma.Write(channel * 2 + 1, (byte)count);
        dma.Write(channel * 2 + 1, (byte)(count >> 8));
        dma.Write(0x0B, (byte)(mode | channel));
        dma.Write(0x0A, (byte)channel);
    }

    private static int Word(Dma8237 dma, int register)
    {
        dma.Write(0x0C, 0);
        int low = dma.Read(register);
        return low | (dma.Read(register) << 8);
    }

    // The states of a number of clocks, with the bus given whenever it is asked for.
    private static string States(Dma8237 dma, int clocks)
    {
        List<string> states = [];
        for (int clock = 0; clock < clocks; clock++)
        {
            dma.HoldAcknowledge = dma.HoldRequest;
            dma.Clock();
            states.Add(dma.State.ToString());
        }

        return string.Join(' ', states);
    }

    // Runs clocks and gives each transfer's channel and address, ending in * when it is the count's last.
    private static string Transfers(Dma8237 dma, int clocks)
    {
        List<string> transfers = [];
        for (int clock = 0; clock < clocks; clock++)
        {
            dma.HoldAcknowledge = dma.HoldRequest;
            dma.Clock();
            if (dma.State == Dma8237State.S4)
            {
                transfers.Add($"{dma.AcknowledgedChannel}:{dma.Address:X4}{(dma.EndOfProcess ? "*" : "")}");
            }
        }

        return string.Join(' ', transfers);
    }

    /// <summary>
    ///  Figure 11: the request is sampled in SI, HRQ rises in the next clock, S1 follows HLDA, DACK begins in S2, and in
    ///  demand mode the next transfer has no S1. HRQ falls in the last S4.
    /// </summary>
    [TestMethod]
    public void ATransferTakesTheClocksOfTheTimingDiagram()
    {
        Dma8237 dma = Create(channel: 2, ToMemory, address: 0x1234, count: 9);
        dma.Clock();
        dma.SetRequest(2, level: true);
        dma.Clock();
        dma.State.Should().Be(Dma8237State.SI);
        dma.HoldRequest.Should().BeFalse();
        dma.Clock();
        dma.State.Should().Be(Dma8237State.SI);
        dma.HoldRequest.Should().BeTrue();
        dma.Clock();
        dma.Clock();
        dma.State.Should().Be(Dma8237State.S0);
        dma.AddressEnable.Should().BeFalse();
        dma.HoldAcknowledge = true;
        dma.Clock();
        dma.State.Should().Be(Dma8237State.S0);
        dma.Clock();
        dma.State.Should().Be(Dma8237State.S1);
        dma.AddressEnable.Should().BeTrue();
        dma.AcknowledgedChannel.Should().Be(-1);
        dma.Clock();
        dma.State.Should().Be(Dma8237State.S2);
        dma.AcknowledgedChannel.Should().Be(2);
        dma.Acknowledge(2).Should().BeFalse("DACK is active low after a reset");
        dma.Acknowledge(1).Should().BeTrue();
        dma.Address.Should().Be(0x1234);
        dma.Transfer.Should().Be(Dma8237Transfer.DeviceToMemory);
        dma.Clock();
        dma.State.Should().Be(Dma8237State.S3);
        dma.Clock();
        dma.State.Should().Be(Dma8237State.S4);
        dma.HoldRequest.Should().BeTrue();
        dma.Clock();
        dma.State.Should().Be(Dma8237State.S2);
        dma.Address.Should().Be(0x1235);
        dma.Clock();
        dma.SetRequest(2, level: false);
        dma.Clock();
        dma.State.Should().Be(Dma8237State.S4);
        dma.HoldRequest.Should().BeFalse();
        dma.AcknowledgedChannel.Should().Be(2);
        dma.Clock();
        dma.State.Should().Be(Dma8237State.SI);
        dma.AcknowledgedChannel.Should().Be(-1);
        dma.Transfer.Should().Be(Dma8237Transfer.None);
        Word(dma, 4).Should().Be(0x1236);
        Word(dma, 5).Should().Be(7);
    }

    /// <summary>
    ///  Single mode gives the bus back between transfers though the request stays, and block mode keeps it though the
    ///  request goes.
    /// </summary>
    [TestMethod]
    public void ModesKeepOrGiveBackTheBus()
    {
        Dma8237 dma = Create(channel: 1, Single | ToDevice, address: 0, count: 9);
        dma.SetRequest(1, level: true);
        States(dma, 15).Should().Be("SI SI S0 S1 S2 S3 S4 SI SI S0 S1 S2 S3 S4 SI");

        dma = Create(channel: 1, Block | ToDevice, address: 0, count: 2);
        dma.SetRequest(1, level: true);
        States(dma, 5).Should().Be("SI SI S0 S1 S2");
        dma.SetRequest(1, level: false);
        States(dma, 10).Should().Be("S3 S4 S2 S3 S4 S2 S3 S4 SI SI");
    }

    /// <summary>
    ///  S1 comes back only for a new high byte of the address, and compressed timing leaves out S3.
    /// </summary>
    [TestMethod]
    public void S1UpdatesTheLatchedByte()
    {
        Dma8237 dma = Create(channel: 0, Block | ToMemory, address: 0x12FE, count: 3);
        dma.SetRequest(0, level: true);
        States(dma, 17).Should().Be("SI SI S0 S1 S2 S3 S4 S2 S3 S4 S1 S2 S3 S4 S2 S3 S4");

        // Memory-to-memory transfers, when enabled, take the bit for compressed timing away from every channel.
        dma = Create(channel: 1, Single | ToMemory, address: 0, count: 3, command: 0x09);
        dma.SetRequest(1, level: true);
        States(dma, 7).Should().Be("SI SI S0 S1 S2 S3 S4");

        dma = Create(channel: 0, Block | ToMemory | Decrement, address: 0x1201, count: 3, command: 0x08);
        dma.SetRequest(0, level: true);
        States(dma, 13).Should().Be("SI SI S0 S1 S2 S4 S2 S4 S1 S2 S4 S2 S4");
        Word(dma, 0).Should().Be(0x11FD);
    }

    /// <summary>
    ///  Figure 13: READY low at the end of S3, or of S2 with compressed timing, puts SW before S4 for as long as it lasts.
    /// </summary>
    /// <param name="command">The command register.</param>
    /// <param name="expected">The states.</param>
    [TestMethod]
    [DataRow((byte)0x00, "SI SI S0 S1 S2 S3 SW SW")]
    [DataRow((byte)0x08, "SI SI S0 S1 S2 SW SW SW")]
    public void ReadyAddsWaitStates(byte command, string expected)
    {
        Dma8237 dma = Create(channel: 3, Single | ToMemory, address: 0, count: 9, command);
        dma.SetRequest(3, level: true);
        dma.Ready = false;
        States(dma, 8).Should().Be(expected);
        dma.Ready = true;
        States(dma, 3).Should().Be("SW S4 SI");
    }

    /// <summary>
    ///  A channel makes one transfer more than its count, the last with EOP low, then masks itself and shows its terminal
    ///  count until the status is read.
    /// </summary>
    [TestMethod]
    public void ACountEndsAfterZero()
    {
        Dma8237 dma = Create(channel: 2, Single | ToMemory, address: 0xFFFF, count: 2);
        dma.SetRequest(2, level: true);
        Transfers(dma, 60).Should().Be("2:FFFF 2:0000 2:0001*");
        Word(dma, 5).Should().Be(0xFFFF);
        dma.Peek(8).Should().Be(0x44);
        dma.Read(8).Should().Be(0x44);
        dma.Read(8).Should().Be(0x40);
        dma.HoldRequest.Should().BeFalse();
    }

    /// <summary>
    ///  Autoinitialization reloads the address and count, and leaves the channel unmasked, as the IBM PC's memory refresh
    ///  has it.
    /// </summary>
    [TestMethod]
    public void AutoinitializationStartsOver()
    {
        Dma8237 dma = Create(channel: 0, Single | ToDevice | Autoinitialize, address: 0x40, count: 1);
        dma.SetRequest(0, level: true);
        Transfers(dma, 35).Should().Be("0:0040 0:0041* 0:0040 0:0041* 0:0040");
    }

    /// <summary>
    ///  EOP pulled low from outside ends the service with the transfer in progress as a terminal count does.
    /// </summary>
    [TestMethod]
    public void ExternalEndOfProcessEndsTheService()
    {
        Dma8237 dma = Create(channel: 1, Block | ToMemory | Autoinitialize, address: 0x100, count: 50);
        dma.SetRequest(1, level: true);
        States(dma, 7).Should().EndWith("S4");
        dma.SetRequest(1, level: false);

        // Figure 11's pulse, from the end of S4 into S2.
        dma.ExternalEndOfProcess = true;
        States(dma, 1).Should().Be("S2");
        dma.ExternalEndOfProcess = false;
        States(dma, 3).Should().Be("S3 S4 SI");
        dma.EndOfProcess.Should().BeFalse();
        dma.Read(8).Should().Be(0x02);
        Word(dma, 2).Should().Be(0x100);
        Word(dma, 3).Should().Be(50);
    }

    /// <summary>
    ///  Fixed priority serves the lowest channel first, and rotating priority puts the last one served behind the others.
    /// </summary>
    /// <param name="command">The command register.</param>
    /// <param name="expected">The transfers.</param>
    [TestMethod]
    [DataRow((byte)0x00, "1:0000 1:0001 1:0002 1:0003 1:0004 1:0005")]
    [DataRow((byte)0x10, "1:0000 2:0000 3:0000 1:0001 2:0001 3:0001")]
    public void PrioritiesChooseTheChannel(byte command, string expected)
    {
        Dma8237 dma = new();
        dma.Write(8, command);
        for (int channel = 1; channel < 4; channel++)
        {
            Program(dma, channel, Single | ToMemory, address: 0, count: 99);
            dma.SetRequest(channel, level: true);
        }

        Transfers(dma, 42).Should().Be(expected);
    }

    /// <summary>
    ///  The program's request needs block mode but no unmasked channel, and ends with the count.
    /// </summary>
    [TestMethod]
    public void SoftwareRequestsNeedBlockMode()
    {
        Dma8237 dma = Create(channel: 3, Block | ToMemory, address: 0, count: 1);
        dma.Write(0x0A, 0x07);
        dma.Write(9, 0x07);
        dma.Peek(8).Should().Be(0x80);
        Transfers(dma, 20).Should().Be("3:0000 3:0001*");
        dma.Read(8).Should().Be(0x08);

        Program(dma, channel: 3, Single | ToMemory, address: 0, count: 1);
        dma.Write(9, 0x07);
        Transfers(dma, 20).Should().BeEmpty();
    }

    /// <summary>
    ///  Reset keeps the mode even when idle; a canceled sample must not shorten the next request's latency.
    /// </summary>
    [TestMethod]
    public void IdleStillSamplesTheLiveRequests()
    {
        Dma8237 dma = Create(channel: 2, Block | ToMemory, address: 0x1234, count: 0);
        dma.Reset();
        States(dma, 3).Should().Be("SI SI SI");
        dma.Write(9, 0x06);
        dma.Clock();
        dma.HoldRequest.Should().BeFalse();
        dma.Write(9, 0x02);
        dma.Clock();
        dma.Write(9, 0x06);
        dma.Clock();
        dma.HoldRequest.Should().BeFalse();
        dma.Clock();
        dma.HoldRequest.Should().BeTrue();
        Transfers(dma, 8).Should().Be("2:1234*");
        dma.State.Should().Be(Dma8237State.SI);
        dma.EndOfProcess.Should().BeFalse();
    }

    /// <summary>
    ///  Returning the pins to their cached levels does not undo a request the controller sampled in between.
    /// </summary>
    [TestMethod]
    public void CachedIdleDoesNotSurviveAClockWithDifferentPins()
    {
        Dma8237 dma = Create(channel: 1, Single | ToMemory, address: 0, count: 0);
        dma.IsIdleForPc().Should().BeTrue();
        dma.SetRequest(1, level: true);
        dma.Clock();
        dma.SetRequest(1, level: false);
        dma.IsIdleForPc().Should().BeFalse();
        dma.Clock();
        dma.IsIdleForPc().Should().BeTrue();
    }

    /// <summary>
    ///  Pins, transfers and registers over a mixed run match the unoptimized controller clock for clock.
    /// </summary>
    [TestMethod]
    public void MixedRequestsMatchTheOriginalTrace()
    {
        Dma8237 dma = new();
        Random random = new(8237);
        ulong hash = 14695981039346656037UL;
        ulong idleHash = hash;
        SampleIdle();
        for (int clock = 0; clock < 60_000; clock++)
        {
            if (random.Next(16) == 0)
            {
                dma.Write(random.Next(16), (byte)random.Next(256));
                SampleIdle();
            }

            if (random.Next(32) == 0)
            {
                dma.SetRequest(random.Next(4), random.Next(2) != 0);
                SampleIdle();
            }

            int read = random.Next(24);
            if (read < 16) { Mix(dma.Read(read)); }
            dma.HoldAcknowledge = random.Next(4) != 0;
            dma.Ready = random.Next(3) != 0;
            dma.ExternalEndOfProcess = random.Next(32) == 0;
            if (!dma.IsIdleForPc()) { dma.Clock(); }
            SampleIdle();
            Mix((int)dma.State);
            Mix(dma.Address);
            Mix(dma.AcknowledgedChannel);
            Mix((int)dma.Transfer);
            Mix(dma.HoldRequest ? 1 : 0);
            Mix(dma.EndOfProcess ? 1 : 0);
            Mix(dma.AddressEnable ? 1 : 0);
            for (int channel = 0; channel < 4; channel++) { Mix(dma.Acknowledge(channel) ? 1 : 0); }
            for (int register = 0; register < 16; register++) { Mix(dma.Peek(register)); }
        }

        hash.Should().Be(6935329871445992669UL);
        idleHash.Should().Be(6595293619380798534UL);
        void Mix(int value) => hash = (hash ^ (uint)value) * 1099511628211UL;
        void SampleIdle() => idleHash = (idleHash ^ (dma.IsIdleForPc() ? 1UL : 0)) * 1099511628211UL;
    }

    /// <summary>
    ///  A masked channel or a disabled chip doesn't ask for the bus, and a request that goes away before the bus comes
    ///  gives it back.
    /// </summary>
    [TestMethod]
    public void OnlyRequestsThatLastTakeTheBus()
    {
        Dma8237 dma = Create(channel: 1, Single | ToMemory, address: 0, count: 9);
        dma.Write(0x0F, 0x02);
        dma.SetRequest(1, level: true);
        States(dma, 3).Should().Be("SI SI SI");
        dma.Write(0x0E, 0);
        dma.Write(8, 0x04);
        States(dma, 3).Should().Be("SI SI SI");
        dma.Write(8, 0x00);
        dma.Clock();
        dma.Clock();
        dma.Clock();
        dma.State.Should().Be(Dma8237State.S0);
        dma.SetRequest(1, level: false);
        dma.Clock();
        dma.HoldRequest.Should().BeFalse();
        States(dma, 2).Should().Be("SI SI");
    }

    /// <summary>
    ///  The command register turns the request and acknowledge pins over.
    /// </summary>
    [TestMethod]
    public void PinsCanBeActiveAtTheOtherLevel()
    {
        Dma8237 dma = Create(channel: 0, Single | ToMemory, address: 0, count: 9, command: 0xC0);
        dma.SetRequest(1, level: true);
        dma.SetRequest(2, level: true);
        dma.SetRequest(3, level: true);
        dma.Peek(8).Should().Be(0x10);
        States(dma, 5).Should().Be("SI SI S0 S1 S2");
        dma.Acknowledge(0).Should().BeTrue();
        dma.Acknowledge(1).Should().BeFalse();
    }

    /// <summary>
    ///  Figure 12: memory to memory takes eight clocks a byte, reading at channel 0's address and writing at channel 1's
    ///  with no acknowledge, until channel 1's count ends.
    /// </summary>
    /// <param name="command">The command register.</param>
    /// <param name="expected">What the destination ends as.</param>
    [TestMethod]
    [DataRow((byte)0x01, new byte[] { 0x11, 0x22, 0x33 })]
    [DataRow((byte)0x03, new byte[] { 0x11, 0x11, 0x11 })]
    public void MemoryMovesToMemory(byte command, byte[] expected)
    {
        byte[] memory = [0x11, 0x22, 0x33, 0, 0, 0, 0, 0];
        Dma8237 dma = Create(channel: 0, Block | ToDevice, address: 0, count: 0, command);
        Program(dma, channel: 1, Block | ToMemory, address: 4, count: 2);
        dma.Write(9, 0x04);
        string states = "";
        for (int clock = 0; clock < 29; clock++)
        {
            dma.HoldAcknowledge = dma.HoldRequest;
            dma.Clock();
            states += $"{dma.State} ";
            dma.AcknowledgedChannel.Should().Be(-1);
            if (dma.State == Dma8237State.S14)
            {
                dma.Transfer.Should().Be(Dma8237Transfer.MemoryRead);
                dma.Temporary = memory[dma.Address];
            }
            else if (dma.State == Dma8237State.S24)
            {
                dma.Transfer.Should().Be(Dma8237Transfer.MemoryWrite);
                memory[dma.Address] = dma.Temporary;
                dma.EndOfProcess.Should().Be(dma.Address == 6);
            }
        }

        const string Byte = "S11 S12 S13 S14 S21 S22 S23 S24 ";
        states.Should().Be($"SI SI S0 {Byte}{Byte}{Byte}SI SI ");
        memory[4..7].Should().Equal(expected);
        dma.Read(0x0D).Should().Be(expected[2]);
        dma.Read(8).Should().Be(0x02);
    }

    /// <summary>
    ///  A cascaded channel only passes the bus on: it acknowledges, with no address, for as long as it is asked.
    /// </summary>
    [TestMethod]
    public void ACascadedControllerWaitsItsTurn()
    {
        Dma8237 first = new();
        first.Write(0x0B, Cascade);
        first.Write(0x0A, 0);
        Dma8237 second = Create(channel: 2, Single | ToMemory, address: 0x5678, count: 9);
        second.SetRequest(2, level: true);
        string transfers = "";
        for (int clock = 0; clock < 20; clock++)
        {
            first.HoldAcknowledge = first.HoldRequest;
            first.Clock();
            second.HoldAcknowledge = first.AcknowledgedChannel == 0;
            second.Clock();
            first.SetRequest(0, second.HoldRequest);
            first.AddressEnable.Should().BeFalse();
            if (second.State == Dma8237State.S4)
            {
                transfers += $"{second.Address:X4} ";
                second.SetRequest(2, level: false);
            }
        }

        transfers.Should().Be("5678 ");
        first.HoldRequest.Should().BeFalse();
        first.AcknowledgedChannel.Should().Be(-1);
    }

    /// <summary>
    ///  Master clear does what RESET does: the masks are set, the other registers and the flip-flop cleared, and the
    ///  channels' addresses and counts kept.
    /// </summary>
    [TestMethod]
    public void MasterClearResetsTheChip()
    {
        Dma8237 dma = Create(channel: 1, Single | ToMemory, address: 0x4321, count: 0, command: 0x10);
        dma.SetRequest(1, level: true);
        States(dma, 8);
        Program(dma, channel: 1, Single | ToMemory, address: 0x4321, count: 0x8765);
        dma.Temporary = 0x55;
        dma.Read(2);
        dma.Write(0x0D, 0xFF);
        dma.Read(2).Should().Be(0x21);
        dma.Read(2).Should().Be(0x43);
        dma.Read(8).Should().Be(0x20);
        dma.Read(0x0D).Should().Be(0);
        dma.Read(0x0A).Should().Be(0xFF);
        States(dma, 3).Should().Be("SI SI SI");
        dma.Write(0x0E, 0);
        States(dma, 3).Should().Be("SI SI S0");
    }
}
