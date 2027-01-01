// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I8086;
using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Pc;

// The logic of sheet 2 of the 64/256K board's diagrams, which makes the processor wait and hands the bus to the 8237.
// Its flip-flops change in the middle of the processor's clock, as CLK rises, but for HOLDA's, which changes as a clock
// starts. The 8284 makes what they say READY for the clock after. A recording of a real PC's bus running the end of the
// demo Area 5150 checks it: see docs/IbmPc.md.
public sealed partial class PcBus
{
    // U82 and the half of U98 that follows it, whose pair makes one wait state from a command's start.
    private bool _wait;
    private bool _waitSeen;

    // The rest of U98 and U67: the bus is free, it is the 8237's (HOLDA), and AEN BRD and DMA WAIT that follow.
    private bool _isBusFree;
    private bool _holdAcknowledge;
    private bool _addressEnable;
    private bool _wasAddressEnable;
    private bool _dmaWait;

    // A port being written, with the byte above it, or -1. A chip takes the byte as the command ends, in T4.
    private int _portWrite = -1;

    // A register of the timer being written, with the byte above it, or -1.
    private int _timerWrite = -1;

    private bool _isCommandActive;
    private IPcCard? _selected;
    private bool _notReady;
    private int _timerPhase;

    // Counter 0's output as the timer's clock last changed it, and the clocks until the processor sees that.
    private bool _timerInterrupt;
    private int _timerInterruptDelay;
    private bool _refreshOutput = true;
    private bool _refreshRequest;
    private bool _adaptersAwake = true;
    private ulong _asleepClocks;

    /// <summary>
    ///  Gets the lines the processor sees in its next clock.
    /// </summary>
    internal I8086Signals Signals =>
        (_notReady ? I8086Signals.NotReady : 0) | (Interrupts.Interrupt ? I8086Signals.InterruptRequest : 0);

    /// <summary>
    ///  Runs one clock of the board, once the processor has run it.
    /// </summary>
    /// <param name="state">The processor's bus state.</param>
    /// <param name="cycle">Its bus cycle.</param>
    /// <param name="address">The cycle's address.</param>
    /// <param name="data">The byte that a write drives.</param>
    /// <param name="isLocked">Whether it asserts LOCK.</param>
    internal void Clock(I8086BusState state, I8086BusCycle cycle, uint address, byte data, bool isLocked)
    {
        if (state == I8086BusState.T4 && _portWrite >= 0)
        {
            WritePort(_portWrite & 0xFFFF, (byte)(_portWrite >> 16));
            _portWrite = -1;
        }

        _holdAcknowledge = (_isBusFree || _holdAcknowledge) && Dma.HoldRequest;
        UpdateCommand(state, cycle, address, data);

        // The processor's status lines are passive from the last clock before T4 until the next cycle's T1.
        bool isPassive = state is I8086BusState.Idle or I8086BusState.T4
            || (!_notReady && state is I8086BusState.T3 or I8086BusState.Wait);

        if (_selected is { IsReady: false })
        {
            _wait = true;
        }
        else if (_waitSeen)
        {
            _wait = false;
        }

        // The 8284 passes on DMA WAIT's start with the next clock, but sees its end only as CLK next rises, a clock later.
        bool dmaWait = _dmaWait;
        _dmaWait = _addressEnable;
        _notReady = _wait || _dmaWait || dmaWait;
        _waitSeen = _wait;
        _wasAddressEnable = _addressEnable;
        _addressEnable = _holdAcknowledge;
        _isBusFree = isPassive && !isLocked && Dma.HoldRequest;

        ClockDma();
        if (_timerInterruptDelay != 0 && --_timerInterruptDelay == 0) { Interrupts.SetRequest(0, _timerInterrupt); }
        if (++_timerPhase == PcTiming.ClocksPerTimerClock) { ClockTimer(); }
        if (_adaptersAwake)
        {
            ClockAwake();
            return;
        }

        Speaker.Clock();
        int requests = _channel.ClockDisplay();
        int line = _channel.DisplayInterruptLine;
        if (line >= 0) { Interrupts.SetRequest(line, requests != 0); }
        _asleepClocks++;
    }

    [MethodImpl(MethodImplOptions.NoInlining)]
    private void ClockAwake()
    {
        CatchUpAdapters();
        // A device callback during this clock can ask for another sample.
        _adaptersAwake = false;
        if (Keyboard.IsActive) { Keyboard.Clock(); }
        Interrupts.SetRequest(1, Keyboard.Interrupt);
        if (Typing.Pending != 0) { Typing.Clock(); }
        Speaker.Clock();
        if (Cassette.Tape is not null) { Cassette.Clock(Timer.Output(2)); }
        int requests = _channel.Clock();
        Interrupts.SetRequest(2, (requests & 0x04) != 0);
        Interrupts.SetRequest(4, (requests & 0x10) != 0);
        Interrupts.SetRequest(7, (requests & 0x80) != 0);
        _adaptersAwake |= Keyboard.IsActive || Typing.Pending != 0 || Cassette.Tape is not null || !_channel.CanSleep;
    }

    private void WakeAdapters() => _adaptersAwake = true;

    private void CatchUpAdapters()
    {
        if (_asleepClocks == 0) { return; }
        _channel.CatchUpIdle(_asleepClocks);
        _asleepClocks = 0;
    }

    /// <summary>
    ///  Takes RESET.
    /// </summary>
    internal void Reset()
    {
        WakeAdapters();
        _wait = _waitSeen = _isBusFree = _holdAcknowledge = _addressEnable = _wasAddressEnable = _dmaWait = false;
        _isCommandActive = _notReady = false;
        _selected = null;
        _portWrite = _timerWrite = -1;
        Dma.Reset();
        Parallel.Reset();
        UpdatePortB();
        IsNmiEnabled = false;
        Diskettes.Reset();
        foreach (IPcCard card in Cards) { card.Reset(); }
    }

    // The 8288 gives a cycle's command from T2 on, unless AEN BRD is on, and then at least 105 ns after that has gone
    // (its data sheet's TAELCV), which the logic sees a clock later.
    private void UpdateCommand(I8086BusState state, I8086BusCycle cycle, uint address, byte data)
    {
        bool isActive = !_addressEnable
            && !_wasAddressEnable
            && state is I8086BusState.T2 or I8086BusState.T3 or I8086BusState.Wait
            && cycle is not (I8086BusCycle.InterruptAcknowledge or I8086BusCycle.Halt);

        if (isActive && !_isCommandActive)
        {
            if (cycle is I8086BusCycle.IoRead or I8086BusCycle.IoWrite)
            {
                _wait = true;
                _selected = PortCardAt((int)address & 0xFFFF);
            }
            else
            {
                Select(address, cycle == I8086BusCycle.MemoryWrite ? data : null);
            }
        }
        else if (!isActive && _isCommandActive)
        {
            _selected = null;
        }

        _isCommandActive = isActive;
    }

    private void Select(uint address, byte? value)
    {
        _selected = address < _ram.Length || address >= RomStart ? null : CardAt(address);
        _selected?.SelectMemory(address, value);
    }

    private void ClockDma()
    {
        Dma.HoldAcknowledge = _holdAcknowledge;
        Dma.Ready = !_wait && !_waitSeen;
        if (Dma.IsIdleForPc()) { return; }
        Dma.Clock();
        switch (Dma.State)
        {
            case Dma8237State.S2:
                if (Dma.AcknowledgedChannel == 0)
                {
                    _refreshRequest = false;
                    Dma.SetRequest(0, level: false);
                }
                else if (Dma.AcknowledgedChannel == 3)
                {
                    // The acknowledge hides the fixed disk adapter's request until the byte has moved.
                    Dma.SetRequest(3, level: false);
                }

                if (Dma.Transfer is Dma8237Transfer.MemoryToDevice or Dma8237Transfer.DeviceToMemory)
                {
                    // A command makes a wait state, but not a refresh's, on channel 0.
                    if (Dma.AcknowledgedChannel != 0) { _wait = true; }
                    Select(DmaAddress, value: null);
                }

                break;
            case Dma8237State.S4:
                Transfer();
                _selected = null;
                break;
        }
    }

    // The page register's four bits: channel 2 has 81h, channel 3 82h, and the other two 83h.
    private uint DmaAddress
    {
        get
        {
            int page = Dma.AcknowledgedChannel switch
            {
                2 => 1,
                3 => 2,
                _ => 3
            };

            return ((uint)_pages[page] << 16) | Dma.Address;
        }
    }

    // Channel 2 is the diskette adapter's, and 3 the fixed disk adapter's. No card has the others, so they read a bus that
    // floats high.
    private void Transfer()
    {
        if (Dma.AcknowledgedChannel == 3 && FixedDisks is { } disks)
        {
            TransferFixedDisk(disks);
            return;
        }

        Upd765 controller = Diskettes.Drives.Controller;
        bool isDiskette = Dma.AcknowledgedChannel == 2;
        switch (Dma.Transfer)
        {
            case Dma8237Transfer.DeviceToMemory:
                WriteMemory(DmaAddress, isDiskette ? controller.AcknowledgeRead() : (byte)0xFF);
                break;
            case Dma8237Transfer.MemoryToDevice:
                byte value = ReadMemory(DmaAddress);
                if (isDiskette) { controller.AcknowledgeWrite(value); }
                break;
            case Dma8237Transfer.Verify when isDiskette:
                controller.AcknowledgeRead();
                break;
        }

        if (!isDiskette) { return; }
        if (Dma.EndOfProcess) { controller.TerminalCount(); }
        Dma.SetRequest(2, Diskettes.DataRequest);
    }

    // The adapter counts its bytes itself, and has no use for the terminal count.
    private void TransferFixedDisk(XtFixedDiskAdapter disks)
    {
        switch (Dma.Transfer)
        {
            case Dma8237Transfer.DeviceToMemory:
                WriteMemory(DmaAddress, disks.ReadData());
                break;
            case Dma8237Transfer.MemoryToDevice:
                disks.WriteData(ReadMemory(DmaAddress));
                break;
        }

        Dma.SetRequest(3, disks.DataRequest);
    }

    private bool IsTimerClockHigh => _timerPhase >= PcTiming.ClocksPerTimerClock / 2;

    private void WriteTimer()
    {
        Timer.Write(_timerWrite & 3, (byte)(_timerWrite >> 16));
        _timerWrite = -1;
    }

    private void ClockTimer()
    {
        _timerPhase = 0;
        bool sample = Timer.Clock();
        if (_timerWrite >= 0)
        {
            WriteTimer();
            sample = true;
        }

        if (sample)
        {
            // The 8253 takes up to 400 ns to change its output and the 8259 up to 350 to pass it on. The real PC's
            // processor sees it 2 clocks later.
            _timerInterrupt = Timer.Output(0);
            _timerInterruptDelay = 2;

            // Counter 1's output going high asks for a refresh, until the 8237 acknowledges it. While it does so a new
            // request is lost, but not in S4: the output rises a clock after the timer's clock falls, with S4 over.
            bool refresh = Timer.Output(1);
            bool isAcknowledged = Dma.AcknowledgedChannel == 0 && Dma.State != Dma8237State.S4;
            if (refresh && !_refreshOutput && !isAcknowledged) { _refreshRequest = true; }
            _refreshOutput = refresh;
            Dma.SetRequest(0, _refreshRequest);
            Speaker.IsDriven = (Parallel.PortB & 0x02) != 0 && Timer.Output(2);
        }

        Diskettes.Drives.Controller.Advance(PcTiming.ClocksPerTimerClock);
        Interrupts.SetRequest(6, Diskettes.Interrupt);
        Dma.SetRequest(2, Diskettes.DataRequest);
        if (FixedDisks is { } disks) { AdvanceFixedDisks(disks); }
    }

    private void AdvanceFixedDisks(XtFixedDiskAdapter disks)
    {
        disks.Advance(PcTiming.ClocksPerTimerClock);
        Interrupts.SetRequest(5, disks.Interrupt);

        // A transfer in progress asks again as it ends.
        if (Dma.AcknowledgedChannel != 3) { Dma.SetRequest(3, disks.DataRequest); }
    }
}
