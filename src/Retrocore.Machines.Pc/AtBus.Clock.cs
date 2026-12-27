// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Cpu.I80286;
using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Pc;

public sealed partial class AtBus
{
    // A refresh takes five clocks of the bus, and HOLD goes away two before the processor has it back.
    private const int RefreshClocks = 3;

    // The processor's RESET when it shuts down, which the board holds for 16 of its clocks.
    private const int ShutdownResetClocks = 16;

    private readonly int _clockHertz;

    // The rest of the 4.77 MHz clock and of the battery's crystal, in parts of the processor's clock.
    private long _channelPhase;
    private long _crystalPhase;
    private int _timerPhase;
    private bool _dmaPhase;

    // The bus cycle on the channel: its card, the wait states left, and the byte that is still to come, or null.
    private IPcCard? _selected;
    private int _waits;
    private bool _isSecondPort;
    private uint? _secondAddress;
    private byte? _secondValue;

    private bool _refreshOutput;
    private bool _refreshRequest;
    private bool _refreshToggle;
    private int _refreshing;
    private bool _dmaWait;
    private int _resetting;
    private bool _inputsAwake = true;
    private bool _adaptersAwake = true;
    private ulong _asleepClocks;

    /// <summary>
    ///  Gets the processor's input lines for its next clock.
    /// </summary>
    internal I80286Signals Signals
    {
        get
        {
            I80286Signals signals = I80286Signals.None;
            if (Interrupts.Interrupt) { signals |= I80286Signals.InterruptRequest; }
            if (_waits > 0) { signals |= I80286Signals.NotReady; }
            if (SecondDma.HoldRequest || _refreshRequest || _refreshing != 0) { signals |= I80286Signals.Hold; }
            if (_resetting != 0 || Keyboard.IsResetting) { signals |= I80286Signals.Reset; }
            return signals;
        }
    }

    /// <summary>
    ///  Runs one of the processor's clocks, after the processor.
    /// </summary>
    /// <param name="isHoldAcknowledged">Whether the processor has given up the bus.</param>
    /// <param name="isShutDown">Whether the processor has shut down.</param>
    internal void StepClock(bool isHoldAcknowledged, bool isShutDown)
    {
        if (_resetting != 0)
        {
            _resetting--;
        }
        else if (isShutDown)
        {
            _resetting = ShutdownResetClocks;
        }

        if (_waits > 0) { Wait(); }
        ClockHold(isHoldAcknowledged);
        if (_inputsAwake) { ClockInputs(); }

        // 52.5/11 MHz, a third of the 14.31818 MHz crystal.
        _channelPhase += (long)PcTiming.Clock.Numerator;
        long period = (long)PcTiming.Clock.Denominator * _clockHertz;
        if (_channelPhase >= period)
        {
            _channelPhase -= period;
            ClockChannel();
        }

        _crystalPhase += Mc146818.TicksPerSecond;
        if (_crystalPhase >= _clockHertz)
        {
            _crystalPhase -= _clockHertz;
            Clock.Tick();
            SecondInterrupts.SetRequest(0, Clock.Interrupt);
        }
    }

    [MethodImpl(MethodImplOptions.NoInlining)]
    private void ClockInputs()
    {
        Typing.Clock();
        Keyboard.Clock();
        Interrupts.SetRequest(1, Keyboard.Interrupt);
        _inputsAwake = Keyboard.IsActive || Typing.Pending != 0;
    }

    private void WakeInputs() => _inputsAwake = true;

    /// <summary>
    ///  Takes the power supply's RESET. The memory, the page registers, the interrupt controllers and the timer keep
    ///  what they hold, as those chips have no reset, and the battery's clock only loses its interrupts and square
    ///  wave.
    /// </summary>
    internal void Reset()
    {
        _selected = null;
        _secondAddress = null;
        _waits = _refreshing = _resetting = 0;
        _refreshRequest = _dmaWait = false;
        Dma.Reset();
        SecondDma.Reset();
        Clock.Reset();
        Keyboard.Reset();
        WritePortB(value: 0);
        IsNmiEnabled = false;
        Diskettes.Reset();
        FixedDisks.Reset();
        foreach (IPcCard card in Cards) { card.Reset(); }
    }

    // Begins a bus cycle, whose value has moved already. The response gives the processor the first wait state, and
    // NotReady the rest: this clock's Wait counts the first.
    private BusResponse Start(int waits, bool isPort, uint address, ushort? word, bool isWord = false)
    {
        _waits = waits;
        _selected = isPort ? PortCardAt((int)address & 0x3FF) : CardAt(address);
        _secondAddress = isWord && (isPort || _selected is not null) ? address + 1 : null;
        _isSecondPort = isPort;
        if (isPort) { return BusResponse.AcknowledgedAfter(1); }
        _selected?.SelectMemory(address, (byte?)word);
        _secondValue = (byte?)(word >> 8);
        return BusResponse.AcknowledgedAfter(1);
    }

    // A card that isn't ready holds the cycle where it is. A word's second byte is a cycle of its own, half the way
    // through.
    private void Wait()
    {
        if (_selected is { IsReady: false }) { return; }
        _waits--;
        if (_secondAddress is { } second && _waits == ByteWaits)
        {
            _secondAddress = null;
            if (_isSecondPort)
            {
                _selected = PortCardAt((int)second & 0x3FF);
            }
            else
            {
                _selected?.SelectMemory(second, _secondValue);
            }
        }
    }

    // The refresh and the DMA controllers take turns with the bus once the processor gives it up.
    private void ClockHold(bool isHoldAcknowledged)
    {
        if (_refreshing != 0)
        {
            _refreshing--;
        }
        else if (_refreshRequest && isHoldAcknowledged && !SecondDma.HoldAcknowledge)
        {
            _refreshRequest = false;
            _refreshToggle = !_refreshToggle;
            _refreshing = RefreshClocks;
        }

        _dmaPhase = !_dmaPhase;
        if (_dmaPhase) { return; }
        SecondDma.HoldAcknowledge = isHoldAcknowledged
            && SecondDma.HoldRequest
            && (SecondDma.HoldAcknowledge || _refreshing == 0);

        SecondDma.SetRequest(0, Dma.HoldRequest);
        SecondDma.Clock();
        Dma.HoldAcknowledge = SecondDma is { State: Dma8237State.Cascade, AcknowledgedChannel: 0 };
        Dma.Ready = !_dmaWait && _selected is not { IsReady: false };
        _dmaWait = false;
        Dma.Clock();
        switch (Dma.State)
        {
            case Dma8237State.S2:
                _dmaWait = true;
                if (Dma.Transfer is Dma8237Transfer.MemoryToDevice or Dma8237Transfer.DeviceToMemory)
                {
                    _selected = CardAt(DmaAddress);
                    _selected?.SelectMemory(DmaAddress, value: null);
                }

                break;
            case Dma8237State.S4:
                Transfer();
                _selected = null;
                break;
        }
    }

    // The page registers: channel 0's is 87h, 1's 83h, 2's 81h and 3's 82h.
    private uint DmaAddress
    {
        get
        {
            int page = Dma.AcknowledgedChannel switch
            {
                0 => 7,
                1 => 3,
                2 => 1,
                _ => 2
            };

            return ((uint)_pages[page] << 16) | Dma.Address;
        }
    }

    // Channel 2 is the diskettes'. The others have no device, so they read a bus that floats high.
    private void Transfer()
    {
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

    private void ClockChannel()
    {
        if (_adaptersAwake)
        {
            ClockAwakeAdapters();
        }
        else
        {
            // The channel's IRQ 2 is interrupt 9 here.
            int requests = _channel.ClockDisplay();
            int line = _channel.DisplayInterruptLine;
            if (line == 2) { SecondInterrupts.SetRequest(1, requests != 0); }
            else if (line == 7) { Interrupts.SetRequest(7, requests != 0); }
            _asleepClocks++;
        }

        Speaker.Clock();
        if (++_timerPhase < PcTiming.ClocksPerTimerClock) { return; }
        _timerPhase = 0;
        for (int counter = 0; counter < Pit8253.CounterCount; counter++) { Timer.Clock(counter); }
        Interrupts.SetRequest(0, Timer.Output(0));
        bool refresh = Timer.Output(1);
        _refreshRequest |= refresh && !_refreshOutput;
        _refreshOutput = refresh;
        Speaker.IsDriven = (_portB & 0x02) != 0 && Timer.Output(2);
        Diskettes.Drives.Controller.Advance(PcTiming.ClocksPerTimerClock);
        Interrupts.SetRequest(6, Diskettes.Interrupt);
        FixedDisks.Advance(PcTiming.ClocksPerTimerClock);
        SecondInterrupts.SetRequest(6, FixedDisks.Interrupt);
        Dma.SetRequest(2, Diskettes.DataRequest);
    }

    [MethodImpl(MethodImplOptions.NoInlining)]
    private void ClockAwakeAdapters()
    {
        CatchUpAdapters();
        _adaptersAwake = false;
        int requests = _channel.Clock();

        // The channel's IRQ 2 is interrupt 9 here.
        SecondInterrupts.SetRequest(1, (requests & 0x04) != 0);
        Interrupts.SetRequest(4, (requests & 0x10) != 0);
        Interrupts.SetRequest(7, (requests & 0x80) != 0);
        _adaptersAwake |= !_channel.CanSleep;
    }

    private void WakeAdapters() => _adaptersAwake = true;

    private void CatchUpAdapters()
    {
        if (_asleepClocks == 0) { return; }
        _channel.CatchUpIdle(_asleepClocks);
        _asleepClocks = 0;
    }
}
