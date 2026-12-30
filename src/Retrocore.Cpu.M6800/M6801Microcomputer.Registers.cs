// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M6800;

public sealed partial class M6801Microcomputer<TBus, TPins>
{
    private const byte Port3InputFlag = 0x80;
    private const byte Port3InterruptEnable = 0x40;
    private const byte Port3OutputStrobeSelect = 0x10;
    private const byte Port3LatchEnable = 0x08;
    private const byte RamEnable = 0x40;

    private readonly byte[] _direction = new byte[4];
    private readonly byte[] _data = new byte[4];
    private readonly int[] _lastOutput = new int[4];
    private byte _port3Control;
    private bool _port3FlagArmed;
    private bool _port3Latched;
    private byte _port3Latch;
    private byte _ramControl;

    private void ResetPeripherals()
    {
        if (_events is { } events) { events.Quiet = 0; }
        _signalKey = -1;
        Mode = _pins.ReadPort(2) & 0x07;
        Array.Clear(_direction);
        Array.Clear(_data);
        Array.Fill(_lastOutput, -1);
        _port3Control = 0;
        _port3FlagArmed = false;
        _port3Latched = false;
        _ramControl = (byte)((_ramControl & 0x80) | RamEnable);
        ResetTimer();
        ResetSerial();
        for (int port = 1; port <= 4; port++)
        {
            UpdatePort(port);
        }

        UpdateSignals();
    }

    private byte ReadRegister(ushort address)
    {
        if (_idle is { } idle && !CanRepeatRead(address)) { idle.IsMarked = false; }
        return ReadRegisterValue(address);
    }

    private byte ReadRegisterValue(ushort address)
    {
        switch (address)
        {
            case 0x02: return MixInputs(ReadPins(1), 0);
            case 0x03: return (byte)((Mode << 5) | (MixInputs(ReadPins(2), 1) & 0x1F));
            case 0x04 when IsSingleChip: return Port3Value(); // Reads the data, with no handshake (manual 3.2.3).
            case 0x06 when IsSingleChip: return ReadPort3();
            case 0x07: return MixInputs(ReadPins(4), 3);
            case 0x08:
                _timerFlagsArmed = (byte)(_timerControl & TimerFlags);
                return _timerControl;
            case 0x09: return ReadCounterHigh();
            case 0x0A: return _counterBuffer;
            case 0x0B: return (byte)(_compare >> 8);
            case 0x0C: return (byte)_compare;
            case 0x0D: return ReadCaptureHigh();
            case 0x0E: return (byte)_capture;
            case 0x0F:
                _port3FlagArmed = (_port3Control & Port3InputFlag) != 0;
                return Port3Status;
            case 0x10: return _isHd6301 ? (byte)0xFF : _rateControl;
            case 0x11:
                _serialFlagsArmed = (byte)(_serialStatus & SerialFlags);
                return _serialStatus;
            case 0x12: return ReadReceiveData();
            case 0x14: return (byte)(_ramControl | 0x3F);
            default: return 0xFF;
        }
    }

    // ReadRegister without its side effects: no flag armed or cleared, no latch, no strobe, and no loop forgotten.
    private byte PeekRegister(ushort address) => address switch
    {
        0x02 => MixInputs(_pins.ReadPort(1), 0),
        0x03 => (byte)((Mode << 5) | (MixInputs(_pins.ReadPort(2), 1) & 0x1F)),
        0x07 => MixInputs(_pins.ReadPort(4), 3),
        0x04 or 0x06 when IsSingleChip => Port3Value(),
        0x08 => _timerControl,
        0x09 => (byte)(_counter >> 8),
        0x0D => (byte)(_capture >> 8),
        0x0F => Port3Status,
        0x11 => _serialStatus,
        0x12 => _receiveData,
        _ => ReadRegisterValue(address)
    };

    private void WriteRegister(ushort address, byte value)
    {
        if (_idle is { } idle)
        {
            if (CanRepeatWrite(address, value)) { return; }
            idle.IsMarked = false;
        }

        if (_events is { } events)
        {
            // These writes change the clock or receiver state; skipped samples belong to the old configuration.
            if (address is 0x09 or 0x0A or 0x10 or 0x11) { SettleReceive(events); }
            events.Quiet = 0;
        }

        switch (address)
        {
            case 0x00 or 0x01 or 0x04 or 0x05:
                int port = address is 0x04 or 0x05 ? address - 2 : address;
                _direction[port] = value;
                if (port == 1) { ForcePort2Directions(); }
                UpdatePort(port + 1);
                break;
            case 0x02 or 0x03 or 0x07:
                _data[address == 0x07 ? 3 : address - 2] = value;
                if (address == 0x03 && IsRamTest && (value & 0x20) != 0)
                {
                    // Writing 1 to PC0 changes mode 4 to mode 5 without a reset.
                    Mode = 5;
                }

                UpdatePort(address == 0x07 ? 4 : address - 1);
                break;
            case 0x06: WritePort3(value); break;
            case 0x08:
                _timerControl = (byte)((_timerControl & TimerFlags) | (value & ~TimerFlags));
                break;
            case 0x09:
                PresetCounter(value);
                if (_events is { } presetEvents) { presetEvents.SettledCounter = _counter; }
                break;
            case 0x0A when _isHd6301:
                WriteCounterLow(value);
                if (_events is { } loadedEvents) { loadedEvents.SettledCounter = _counter; }
                break;
            case 0x0B or 0x0C: WriteCompare(address == 0x0B, value); break;
            case 0x0F:
                _port3Control = (byte)((_port3Control & Port3InputFlag) | (value & ~Port3InputFlag));
                break;
            case 0x10: WriteRateControl(value); break;
            case 0x11: WriteSerialControl(value); break;
            case 0x13: WriteTransmitData(value); break;
            case 0x14: _ramControl = (byte)(value & 0xC0); break;
        }
    }

    // The HD6301V1's unused bits read as 1s (the handbook's Table 2-2-1), and its rate and mode control register, which
    // can only be written, as $FF (7.1).
    private byte Port3Status => _isHd6301 ? (byte)(_port3Control | 0x27) : _port3Control;

    private byte ReadPort3()
    {
        ClearPort3FlagIfArmed();
        byte value = Port3Value();

        _port3Latched = false;
        if ((_port3Control & Port3OutputStrobeSelect) == 0) { _pins.StrobeOutput(); }
        return value;
    }

    // A latched read gives the latched input levels and the current output levels (manual 3.2.3).
    private byte Port3Value() =>
        MixInputs((_port3Control & Port3LatchEnable) != 0 && _port3Latched ? _port3Latch : _pins.ReadPort(3), 2);

    private void WritePort3(byte value)
    {
        _data[2] = value;
        if (!IsSingleChip) { return; }
        ClearPort3FlagIfArmed();
        UpdatePort(3);
        if ((_port3Control & Port3OutputStrobeSelect) != 0) { _pins.StrobeOutput(); }
    }

    private void ClearPort3FlagIfArmed()
    {
        if (!_port3FlagArmed) { return; }
        if (_events is { } events) { events.Quiet = 0; }
        _port3FlagArmed = false;
        _port3Control &= unchecked((byte)~Port3InputFlag);
    }

    private byte MixInputs(byte pins, int index)
    {
        byte driven = DrivenBits(index + 1, out byte output);
        return (byte)((pins & ~driven) | (output & driven));
    }

    // Port 2's directions follow the SCI: TE sets P24's, RE clears P23's, and CC1 sets P22's to the complement of CC0.
    private void ForcePort2Directions()
    {
        ref byte direction = ref _direction[1];
        if ((_serialStatus & TransmitEnable) != 0) { direction |= 0x10; }
        if ((_serialStatus & ReceiveEnable) != 0) { direction &= unchecked((byte)~0x08); }
        if ((_rateControl & 0x08) != 0)
        {
            direction = (_rateControl & 0x04) != 0 ? (byte)(direction & ~0x04) : (byte)(direction | 0x04);
        }
    }

    // The pins a port drives and their levels.
    private byte DrivenBits(int port, out byte value)
    {
        byte driven = _direction[port - 1];
        value = (byte)(_data[port - 1] & driven);
        if (port == 2)
        {
            driven &= 0x1F;
            value &= 0x1F;

            // P21 outputs the timer's output level register, not the data register.
            value = (byte)((value & ~0x02) | (_outputLevel ? driven & 0x02 : 0));
            if ((_serialStatus & TransmitEnable) != 0)
            {
                value = (byte)((value & ~0x10) | (_transmitLevel ? 0x10 : 0));
            }

            if ((_rateControl & 0x0C) == 0x08)
            {
                value = (byte)((value & ~0x04) | (_clockOut ? 0x04 : 0));
            }
        }
        else if (IsBusPort(port))
        {
            // Ports 3 and 4 carry the external bus in the expanded modes; port 4's bits set as inputs stay readable in
            // modes 5 and 6, where its outputs are address lines.
            driven = port == 4 && Mode is 5 or 6 ? driven : (byte)0;
            value = 0;
        }

        return driven;
    }

    // Whether the mode gives a port to the external bus.
    private bool IsBusPort(int port) =>
        port switch
        {
            1 => !HasPort1,
            3 or 4 => !IsSingleChip,
            _ => false
        };

    private void UpdatePort(int port)
    {
        byte driven = DrivenBits(port, out byte value);
        if (IsBusPort(port)) { return; }
        int output = (driven << 8) | value;
        if (_lastOutput[port - 1] == output) { return; }
        _lastOutput[port - 1] = output;
        _pins.WritePort(port, value, driven);
    }
}
