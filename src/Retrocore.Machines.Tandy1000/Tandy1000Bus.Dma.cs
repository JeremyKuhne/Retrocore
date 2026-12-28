// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Pc;

namespace Retrocore.Machines.Tandy1000;

// The DMA controller, what asks for it, and the bytes it moves.
public sealed partial class Tandy1000Bus
{
    private const int RefreshChannel = 0;
    private const int FloppyChannel = 2;
    private const int FixedDiskChannel = 3;

    // The SX's DMA chip divides the 14.31818 MHz clock by three for its 8237 at either speed of the CPU, and the 1000's
    // CPU has the same clock.
    private const int DotsPerDmaClock = Tandy1000Timing.DotsPerSlowClock;

    // The floppy controller's request reaches the DMA's 1 us after it is made ("DFDCDRQ").
    private const int FloppyRequestDelay = 14;

    // Port 81h is channel 2's, 82h channel 3's and 83h the others'.
    private readonly byte[] _dmaPages = new byte[4];

    private int _dmaDots;
    private int _dmaWaits;
    private int _floppyRequestDots;
    private bool _floppyAcknowledged;
    private bool _fixedDiskAcknowledged;
    private bool _refreshOutput;
    private bool _refreshRequest;

    /// <summary>
    ///  Gets the DMA controller, at ports <c>00h</c> to <c>0Fh</c>, or <see langword="null"/> in a 1000 with 128K.
    /// </summary>
    public Dma8237? Dma { get; }

    /// <summary>
    ///  Gets the last address that DMA put on the bus.
    /// </summary>
    public uint DmaAddress { get; private set; }

    // The end of a count of the timer's counter 1 leaves a request, which stays until it is acknowledged.
    private void RequestRefresh()
    {
        bool output = Timer.Output(1);
        _refreshRequest |= output && !_refreshOutput;
        _refreshOutput = output;
    }

    private void AdvanceDma(int dots)
    {
        if (Dma is not { } dma) { return; }

        bool floppyAsks = (_driveControl & 0x08) != 0 && Floppy.Controller.DataRequest && !_floppyAcknowledged;
        _floppyRequestDots = floppyAsks ? Math.Min(_floppyRequestDots + dots, FloppyRequestDelay) : 0;

        _dmaDots += dots;
        while (_dmaDots >= DotsPerDmaClock)
        {
            _dmaDots -= DotsPerDmaClock;
            ClockDma(dma);
        }
    }

    private void ClockDma(Dma8237 dma)
    {
        dma.SetRequest(RefreshChannel, _refreshRequest);
        dma.SetRequest(FloppyChannel, _floppyRequestDots == FloppyRequestDelay);
        dma.SetRequest(FixedDiskChannel, FixedDisks is { DataRequest: true } && !_fixedDiskAcknowledged);
        if (dma.IsIdle) { return; }
        dma.Clock();
        switch (dma.State)
        {
            case Dma8237State.S2:
                int channel = dma.AcknowledgedChannel;
                if (channel == RefreshChannel) { _refreshRequest = false; }

                // The acknowledge ends the floppy controller's request, so that it asks for one byte at a time.
                if (channel == FloppyChannel)
                {
                    _floppyAcknowledged = true;
                    _floppyRequestDots = 0;
                }

                // The fixed disk adapter's too, which asks again when it ends.
                if (channel == FixedDiskChannel) { _fixedDiskAcknowledged = true; }

                DmaAddress = ((uint)_dmaPages[channel < 2 ? 3 : channel - 1] << 16) | dma.Address;

                // The wait that every port cycle has.
                dma.Ready = false;
                break;
            case Dma8237State.S3:
                _dmaWaits = IsShared(DmaAddress) && dma.AcknowledgedChannel != RefreshChannel
                    ? Math.Max(1, SharedWaits(DotsPerDmaClock))
                    : 1;

                dma.Ready = _dmaWaits == 1;
                break;
            case Dma8237State.SW:
                dma.Ready = --_dmaWaits <= 1;
                break;
            case Dma8237State.S4:
                Transfer(dma);
                break;
        }
    }

    private bool IsShared(uint address) =>
        AreaAt(address) is Tandy1000MemoryArea.SharedRam or Tandy1000MemoryArea.VideoWindow;

    private void Transfer(Dma8237 dma)
    {
        bool isFloppy = dma.AcknowledgedChannel == FloppyChannel;
        XtFixedDiskAdapter? disks = dma.AcknowledgedChannel == FixedDiskChannel ? FixedDisks : null;
        switch (dma.Transfer)
        {
            case Dma8237Transfer.DeviceToMemory:
                Poke(DmaAddress, isFloppy ? Floppy.Controller.AcknowledgeRead() : disks?.ReadData() ?? OpenBus);
                break;
            case Dma8237Transfer.MemoryToDevice when isFloppy:
                Floppy.Controller.AcknowledgeWrite(ReadMemory(DmaAddress));
                break;
            case Dma8237Transfer.MemoryToDevice:
                disks?.WriteData(ReadMemory(DmaAddress));
                break;
            case Dma8237Transfer.Verify when isFloppy:
                // The controller has its acknowledge, and nothing takes the byte.
                _ = Floppy.Controller.AcknowledgeRead();
                break;
        }

        // The fixed disk adapter counts its bytes itself, and has no use for the terminal count.
        _fixedDiskAcknowledged = false;
        if (isFloppy)
        {
            _floppyAcknowledged = false;
            if (dma.EndOfProcess) { Floppy.Controller.TerminalCount(); }
        }
    }

    private void ResetDma()
    {
        Dma?.Reset();
        _refreshRequest = _floppyAcknowledged = _fixedDiskAcknowledged = false;
    }
}
