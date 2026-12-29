// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M6800;

public sealed partial class M6801Microcomputer<TBus, TPins>
{
    private void StepEventCycle(M6801EventState events)
    {
        bool resetting = (_signals & M6800Signals.Reset) != 0;
        _cpu.StepCycle();
        if (resetting)
        {
            ResetPeripherals();
        }
        else if (--events.Quiet > 0)
        {
            _counter++;
            if (_cpu.Signals != _lastCpuSignals || _cpu.InternalInterruptVector != _lastInternalVector)
            {
                UpdateSignals();
            }
        }
        else
        {
            TickPeripheralEvent(events);
        }

        if (Stepped is { } stepped
            && (_cpu.IsInstructionBoundary || _cpu.FetchedOpcode || _cpu.IsTakingInterrupt || _cpu.IsResetting))
        {
            stepped();
        }
    }

    private void TickPeripheralEvent(M6801EventState events)
    {
        SettleReceive(events);
        TickTimer();
        TickSerial();
        UpdateSignals();

        events.SettledCounter = _counter;
        events.SettledSerialInput = events.SerialInput;

        // Other SCI modes keep their pin polling. The HD6301V1's compare hold-off can still have a clock left.
        if ((_rateControl & 0x0C) != 4 || _compareInhibited != 0)
        {
            events.Quiet = 0;
            return;
        }

        int next = Math.Min(ClocksUntil(_compare), ClocksUntil(_isHd6301 ? (ushort)0 : (ushort)0xFFFF));
        int shift = SampleShift();
        if ((_serialStatus & TransmitEnable) != 0
            && (_preambleBits != 0 || _transmitBit != 0 || (_serialStatus & TransmitEmpty) == 0))
        {
            int bitClocks = 8 << shift;
            next = Math.Min(next, bitClocks - (_counter & (bitClocks - 1)));
        }

        int samples = SamplesUntilReceiveEvent(events.SerialInput);
        if (samples > 0)
        {
            int sampleMask = (1 << shift) - 1;
            next = Math.Min(next, (samples << shift) - (_counter & sampleMask));
        }

        events.Quiet = next;
    }

    private int ClocksUntil(ushort counter) => (ushort)(counter - _counter - 1) + 1;

    private int SampleShift()
    {
        int rate = _rateControl & 3;
        return rate == 3 ? 9 : (rate * 3) + 1;
    }

    private int SamplesUntilReceiveEvent(bool serialInput)
    {
        if ((_serialStatus & ReceiveEnable) == 0) { return 0; }
        if ((_serialStatus & WakeUp) != 0)
        {
            if (_receiving) { return 1; }
            return serialInput ? Math.Max(1, WakeUpClocks - _onesClocks) : 0;
        }

        if (_receiving) { return 8 - ((_receivePhase + 4) & 7); }
        if (_receiverReady) { return serialInput ? 0 : 1; }
        return serialInput ? 2 - _idleClocks : 0;
    }

    // Through the last completed clock, samples skipped by the deadline only change these private counts. Use
    // the old line even if a peer on the wire has already stepped and changed the level this clock.
    private void SettleReceive(M6801EventState events)
    {
        int cycles = (ushort)(_counter - events.SettledCounter);
        if (cycles != 0 && (_serialStatus & ReceiveEnable) != 0 && (_rateControl & 0x0C) == 4)
        {
            int shift = SampleShift();
            int samples = (cycles + (events.SettledCounter & ((1 << shift) - 1))) >> shift;
            if (samples != 0)
            {
                _onesClocks = events.SettledSerialInput ? Math.Min(_onesClocks + samples, WakeUpClocks) : 0;
                if ((_serialStatus & WakeUp) == 0)
                {
                    if (_receiving) { _receivePhase += samples; }
                    else if (!_receiverReady) { _idleClocks = events.SettledSerialInput ? _idleClocks + samples : 0; }
                }
            }
        }

        events.SettledCounter = _counter;
    }
}
