// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips.Scsi;
using Retrocore.Media;

namespace Retrocore.Tests;

/// <summary>
///  <see cref="Ncr5380"/> against the NCR design manual: its registers, arbitration, interrupts and DMA handshake.
/// </summary>
[TestClass]
public sealed class Ncr5380Tests
{
    private const byte Interrupt = 0x10;
    private const byte DmaRequest = 0x40;
    private const byte PhaseMatch = 0x08;
    private const byte BusyError = 0x04;

    /// <summary>
    ///  The RESET pin clears the registers and leaves nothing on the bus.
    /// </summary>
    [TestMethod]
    public void ResetClearsTheRegisters()
    {
        ScsiHost host = new();
        for (int register = 0; register < 4; register++) { host.Chip.Write(register, 0x01); }
        host.Chip.Reset();
        for (int register = 0; register < 5; register++)
        {
            Assert.AreEqual(0, host.Chip.Read(register), $"{register}");
        }

        // Nothing on the bus matches an expected phase of 0.
        Assert.AreEqual(PhaseMatch, host.Chip.Read(5));
        Assert.AreEqual(ScsiSignals.None, host.Bus.Signals);
    }

    /// <summary>
    ///  Each bit of the initiator command register asserts its signal, but for the data in another phase.
    /// </summary>
    [TestMethod]
    public void TheInitiatorCommandRegisterDrivesTheBus()
    {
        ScsiHost host = new();
        host.Chip.Write(0, 0xA5);
        host.Chip.Write(1, 0x1F);
        Assert.AreEqual(
            ScsiSignals.Acknowledge | ScsiSignals.Busy | ScsiSignals.Select | ScsiSignals.Attention,
            host.Bus.Signals);

        Assert.AreEqual(0xA5, host.Bus.Data);
        Assert.AreEqual(0xA5, host.Chip.Read(0));
        Assert.AreEqual(0x1F, host.Chip.Read(1));

        // BSY, SEL, and the parity of four true lines.
        Assert.AreEqual(0x43, host.Chip.Read(4));
        Assert.AreEqual(0x0B, host.Chip.Read(5));

        // An unexpected phase takes the data off the bus, and so does an input phase, though it is expected.
        host.Chip.Write(3, 0x02);
        Assert.IsFalse(host.Bus.IsDataDriven);
        Ncr5380 target = new(host.Bus);
        target.Write(2, 0x40);
        target.Write(3, 0x02);
        Assert.IsTrue(host.Bus.IsDataDriven);
        target.Write(3, 0x01);
        host.Chip.Write(3, 0x01);
        Assert.IsFalse(host.Bus.IsDataDriven);
        target.Write(3, 0);

        // The test mode takes everything off, and doesn't read back.
        host.Chip.Write(3, 0);
        host.Chip.Write(1, 0x5F);
        Assert.AreEqual(ScsiSignals.None, host.Bus.Signals);
        Assert.IsFalse(host.Bus.IsDataDriven);
        Assert.AreEqual(0x1F, host.Chip.Read(1));
    }

    /// <summary>
    ///  In target mode the target command register drives the phase and REQ, and ACK and ATN stay off.
    /// </summary>
    [TestMethod]
    public void ATargetDrivesThePhaseAndNotTheInitiatorsSignals()
    {
        ScsiHost host = new();
        host.Chip.Write(2, 0x40);
        host.Chip.Write(3, 0x0F);
        host.Chip.Write(1, 0x1B);
        Assert.AreEqual(ScsiSignals.Busy | ScsiSignals.Request | ScsiSignals.Phase, host.Bus.Signals);
        Assert.IsTrue(host.Bus.IsDataDriven);
    }

    /// <summary>
    ///  Arbitration starts once the bus is free, and another device's SEL ends it.
    /// </summary>
    [TestMethod]
    public void ArbitrationWaitsForAFreeBusAndLosesToSelect()
    {
        ScsiHost host = new();
        Ncr5380 other = new(host.Bus);
        other.Write(1, 0x08);
        host.Chip.Write(0, 0x80);
        host.Chip.Write(2, 0x01);
        Assert.AreEqual(0, host.Chip.Read(1));

        // BSY falls, and the chip takes the bus with its ID.
        other.Write(1, 0);
        Assert.AreEqual(0x40, host.Chip.Read(1));
        Assert.AreEqual(ScsiSignals.Busy, host.Bus.Signals);
        Assert.AreEqual(0x80, host.Bus.Data);

        // Another device's SEL ends that.
        other.Write(1, 0x04);
        Assert.AreEqual(0x60, host.Chip.Read(1));
        Assert.AreEqual(ScsiSignals.Select, host.Bus.Signals);
        Assert.IsFalse(host.Bus.IsDataDriven);
        host.Chip.Write(2, 0);
        Assert.AreEqual(0, host.Chip.Read(1));
    }

    /// <summary>
    ///  RST interrupts once and clears the registers of every chip on the bus.
    /// </summary>
    [TestMethod]
    public void AResetOnTheBusInterruptsAndClears()
    {
        ScsiHost host = new();
        Ncr5380 other = new(host.Bus);
        host.Chip.Write(2, 0x20);
        other.Write(3, 0x07);
        Assert.IsFalse(host.Chip.InterruptRequest);
        other.Write(1, 0x80);
        Assert.IsTrue(host.Chip.InterruptRequest);
        Assert.AreEqual(0, host.Chip.Read(2));
        Assert.AreEqual(0x80, host.Chip.Read(4));

        // The chip that asserts it is reset too, but for its own RST bit.
        Assert.IsTrue(other.InterruptRequest);
        Assert.AreEqual(0, other.Read(3));
        Assert.AreEqual(0x80, other.Read(1));

        host.Chip.Read(7);
        Assert.IsFalse(host.Chip.InterruptRequest);
        other.Write(1, 0);
        Assert.IsFalse(host.Chip.InterruptRequest);
    }

    /// <summary>
    ///  A selection interrupts where one of its IDs is in the select enable register.
    /// </summary>
    [TestMethod]
    public void ASelectionInterruptsAnEnabledId()
    {
        ScsiHost host = new();
        Ncr5380 other = new(host.Bus);
        host.Chip.Write(4, 0x80);
        other.Write(0, 0x41);
        other.Write(1, 0x05);
        Assert.IsFalse(host.Chip.InterruptRequest);
        other.Write(0, 0x81);
        Assert.IsTrue(host.Chip.InterruptRequest);

        // It is the beginning of the selection that interrupts.
        host.Chip.Read(7);
        other.Write(1, 0x07);
        Assert.IsFalse(host.Chip.InterruptRequest);

        // Or that of its ID's enable.
        host.Chip.Write(4, 0);
        host.Chip.Write(4, 0x01);
        Assert.IsTrue(host.Chip.InterruptRequest);
    }

    /// <summary>
    ///  A monitored BSY that goes false interrupts and clears what the chip asserts.
    /// </summary>
    [TestMethod]
    public void TheLossOfBusyInterruptsAndLetsGoOfTheBus()
    {
        ScsiHost host = new();
        Ncr5380 other = new(host.Bus);
        other.Write(1, 0x08);
        host.Chip.Write(2, 0x04 | 0x02);
        host.Chip.Write(1, 0x03);
        Assert.IsFalse(host.Chip.InterruptRequest);
        other.Write(1, 0);
        Assert.IsTrue(host.Chip.InterruptRequest);
        Assert.AreEqual(BusyError, host.Chip.Read(5) & BusyError);
        Assert.AreEqual(0, host.Chip.Read(1));
        Assert.AreEqual(0x04, host.Chip.Read(2));

        // A target's signals go too, until the error is cleared.
        host.Chip.Write(3, 0x0F);
        host.Chip.Write(2, 0x44);
        Assert.AreEqual(ScsiSignals.None, host.Bus.Signals);
        host.Chip.Write(2, 0x40);
        host.Chip.Read(7);
        Assert.AreEqual(ScsiSignals.Request | ScsiSignals.Phase, host.Bus.Signals);
    }

    /// <summary>
    ///  The driver in the NCR manual's appendix monitors BSY while it selects, which is no error.
    /// </summary>
    [TestMethod]
    public void ASelectionIsNotALossOfBusy()
    {
        ScsiHost host = new();
        host.Bus.Add(new ScsiHardDisk(0, new MemoryBlockDevice(new byte[512])));
        host.Chip.Write(0, 0x80);
        host.Chip.Write(2, 0x01);
        host.Chip.Write(1, 0x0C);
        host.Chip.Write(2, 0x05);
        host.Chip.Write(0, 0x81);
        host.Chip.Write(1, 0x0F);
        host.Chip.Write(2, 0x04);
        host.Chip.Write(1, 0x07);
        Assert.IsFalse(host.Chip.InterruptRequest);
        Assert.AreEqual(0x07, host.Chip.Read(1));
        host.Chip.Write(1, 0x02);
        Assert.AreEqual(ScsiHost.MessageOut, host.Phase);
        Assert.IsFalse(host.Chip.InterruptRequest);
    }

    /// <summary>
    ///  Only another device's SEL loses the arbitration, not the end of the chip's own.
    /// </summary>
    [TestMethod]
    public void ItsOwnSelectDoesNotLoseTheArbitration()
    {
        ScsiHost host = new();
        host.Chip.Write(2, 0x01);
        host.Chip.Write(1, 0x04);
        host.Chip.Write(1, 0);
        Assert.AreEqual(0x40, host.Chip.Read(1));
        Assert.AreEqual(ScsiSignals.Busy, host.Bus.Signals);
    }

    /// <summary>
    ///  The DMA mode can't be set while BSY is false.
    /// </summary>
    [TestMethod]
    public void DmaModeNeedsBusy()
    {
        ScsiHost host = new();
        host.Chip.Write(2, 0x02);
        Assert.AreEqual(0, host.Chip.Read(2));
    }

    /// <summary>
    ///  Bad parity is latched where its check is enabled, and interrupts where that is.
    /// </summary>
    [TestMethod]
    public void ParityIsCheckedOnlyWhereItIsEnabled()
    {
        // Undriven lines have no parity.
        ScsiHost host = new();
        host.Chip.Read(0);
        Assert.AreEqual(0, host.Chip.Read(5) & 0x20);
        host.Chip.Write(2, 0x20);
        host.Chip.Read(0);
        Assert.AreEqual(0x20, host.Chip.Read(5) & 0x30);
        host.Chip.Write(2, 0x30);
        host.Chip.Read(0);
        Assert.AreEqual(0x30, host.Chip.Read(5) & 0x30);
        host.Chip.Read(7);
        Assert.AreEqual(0, host.Chip.Read(5) & 0x30);
    }

    /// <summary>
    ///  A DMA receive latches each byte, holds ACK until it is read, and interrupts at the next phase.
    /// </summary>
    [TestMethod]
    public void ADmaReceiveAcknowledgesEachByteOnceItIsRead()
    {
        (ScsiHost host, MemoryBlockDevice blocks) = Start(0x08);
        Ncr5380 chip = host.Chip;
        chip.Write(3, ScsiHost.DataIn);
        chip.Write(2, 0x02);
        Assert.AreEqual(0, chip.Read(5) & DmaRequest);
        chip.Write(7, 0);

        byte[] expected = new byte[512];
        blocks.ReadBlock(0, expected);
        for (int i = 0; i < 512; i++)
        {
            // The byte is latched, and ACK waits for it to be read.
            Assert.AreEqual(DmaRequest | PhaseMatch | 0x01, chip.Read(5), $"byte {i}");
            Assert.AreEqual(0, chip.Read(4) & 0x20);
            Assert.AreEqual(expected[i], chip.Read(6));
            Assert.AreEqual(expected[i], chip.ReadDma());
        }

        // The status is another phase: an interrupt, and no request.
        Assert.IsTrue(chip.InterruptRequest);
        Assert.AreEqual(Interrupt, chip.Read(5));
        chip.Write(2, 0);
        chip.Read(7);
        Assert.IsFalse(chip.InterruptRequest);
        Assert.AreEqual((0, 0), host.Finish());
    }

    /// <summary>
    ///  A DMA send holds the last byte's ACK until the DMA mode is cleared.
    /// </summary>
    [TestMethod]
    public void ADmaSendHoldsTheLastAcknowledge()
    {
        (ScsiHost host, MemoryBlockDevice blocks) = Start(0x0A);
        Ncr5380 chip = host.Chip;
        chip.Write(3, ScsiHost.DataOut);
        chip.Write(1, 0x01);
        chip.Write(2, 0x02);
        chip.Write(5, 0);
        for (int i = 0; i < 512; i++)
        {
            Assert.AreEqual(DmaRequest, chip.Read(5) & DmaRequest, $"byte {i}");
            chip.WriteDma((byte)(i * 3));
        }

        // The target took the last byte, and ACK keeps it from going on.
        Assert.AreEqual(0x01, chip.Read(5) & 0x01);
        Assert.IsNull(host.Phase);
        Assert.IsFalse(chip.InterruptRequest);
        chip.Write(2, 0);
        chip.Write(1, 0);
        Assert.AreEqual((0, 0), host.Finish());

        byte[] written = new byte[512];
        blocks.ReadBlock(0, written);
        CollectionAssert.AreEqual(Enumerable.Range(0, 512).Select(i => (byte)(i * 3)).ToArray(), written);
    }

    /// <summary>
    ///  A DMA transfer doesn't acknowledge a request in a phase it doesn't expect.
    /// </summary>
    [TestMethod]
    public void ADmaTransferDoesNotAnswerAnotherPhase()
    {
        (ScsiHost host, _) = Start(0x08);
        host.Chip.Write(3, ScsiHost.Status);
        host.Chip.Write(2, 0x02);
        host.Chip.Write(7, 0);
        Assert.AreEqual(0, host.Chip.Read(5) & (DmaRequest | PhaseMatch | 0x01));
        Assert.AreEqual(ScsiHost.DataIn, host.Phase);
    }

    /// <summary>
    ///  A peek neither clears the interrupt nor checks the parity.
    /// </summary>
    [TestMethod]
    public void PeekHasNoEffects()
    {
        ScsiHost host = new();
        Ncr5380 other = new(host.Bus);
        other.Write(1, 0x80);
        Assert.AreEqual(0, host.Chip.Peek(7));
        Assert.IsTrue(host.Chip.InterruptRequest);
        host.Chip.Write(2, 0x30);
        host.Chip.Peek(0);
        Assert.AreEqual(0, host.Chip.Peek(5) & 0x20);
    }

    // A disk that has a six-byte command for its first block.
    private static (ScsiHost Host, MemoryBlockDevice Blocks) Start(byte operation)
    {
        byte[] image = new byte[512 * 4];
        for (int i = 0; i < image.Length; i++) { image[i] = (byte)((i * 7) + (i >> 8)); }
        MemoryBlockDevice blocks = new(image, isReadOnly: false);
        ScsiHost host = new();
        host.Bus.Add(new ScsiHardDisk(0, blocks));
        Assert.IsTrue(host.Select(0));
        host.Send(ScsiHost.Command, operation, 0, 0, 0, 1, 0);
        return (host, blocks);
    }
}
