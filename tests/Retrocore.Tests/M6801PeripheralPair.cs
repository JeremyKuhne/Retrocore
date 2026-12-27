// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6800;
using Retrocore.Perf;

namespace Retrocore.Tests;

/// <summary>
///  Runs the clocked and event-driven MC6801 with the same firmware, pins and register accesses.
/// </summary>
internal sealed class M6801PeripheralPair
{
    private readonly M6801Microcomputer<RamBus, M6801TestPins> _eager;
    private readonly M6801Microcomputer<RamBus, M6801TestPins> _events;
    private int _eagerSteps;
    private int _eventSteps;

    /// <summary>
    ///  Starts both chips from reset with a seeded instruction mix and a separate address for each interrupt.
    /// </summary>
    /// <param name="capture">Whether P20 may change during the run.</param>
    public M6801PeripheralPair(bool capture = false)
    {
        byte[] rom = new byte[0x800];
        Random random = new(6801);
        byte[] opcodes = [0x86, 0xC6, 0x8B, 0x88, 0x97, 0x96, 0xDC];
        rom[0] = 0x8E; // LDS #$00FF
        rom[2] = 0xFF;
        rom[3] = 0x0E; // CLI
        for (int index = 4; index < 0x700; index += 2)
        {
            rom[index] = opcodes[random.Next(opcodes.Length)];
            rom[index + 1] = (byte)random.Next(0x80, 0xC0);
        }

        rom[0x700] = 0x7E; // JMP $F804
        rom[0x701] = 0xF8;
        rom[0x702] = 4;
        for (int index = 0x710; index < 0x720; index++) { rom[index] = 0x3B; } // RTI
        for (int index = 0x7F0; index < 0x7FE; index += 2)
        {
            rom[index] = 0xFF;
            rom[index + 1] = (byte)(0x10 + index - 0x7F0);
        }

        rom[0x7FE] = 0xF8;
        _eager = Create(events: false);
        _events = Create(events: true);
        _eager.Stepped = () => _eagerSteps++;
        _events.Stepped = () => _eventSteps++;

        M6801Microcomputer<RamBus, M6801TestPins> Create(bool events)
        {
            M6801TestPins pins = new() { HasCaptureInput = capture, ReportSerialInputChanges = events };
            pins.Inputs[2] = 0x0F;
            M6801Microcomputer<RamBus, M6801TestPins> chip = new(new RamBus(new byte[0x10000]), pins, rom);
            chip.Reset();
            return chip;
        }
    }

    /// <summary>
    ///  Applies a bus write to both chips.
    /// </summary>
    /// <param name="address">The bus address.</param>
    /// <param name="value">The value written.</param>
    public void Write(ushort address, byte value)
    {
        _eager.Processor.Bus.Write(address, value);
        _events.Processor.Bus.Write(address, value);
    }

    /// <summary>
    ///  Reads both buses with side effects and compares the returned bytes.
    /// </summary>
    /// <param name="address">The bus address.</param>
    /// <returns>The reference byte read.</returns>
    public byte Read(ushort address)
    {
        byte value = _eager.Processor.Bus.Read(address);
        _events.Processor.Bus.Read(address).Should().Be(value, $"register ${address:X2} at cycle {_eager.CycleCount}");
        return value;
    }

    /// <summary>
    ///  Drives P23 on both chips.
    /// </summary>
    /// <param name="high">The input line level.</param>
    public void SetLine(bool high)
    {
        _eager.Pins.SetSerialInput(high);
        _events.Pins.SetSerialInput(high);
    }

    /// <summary>
    ///  Drives the external serial clock and timer input capture pins.
    /// </summary>
    /// <param name="clock">P22's level.</param>
    /// <param name="capture">P20's level.</param>
    public void SetClockAndCapture(bool clock, bool capture)
    {
        Set(_eager.Pins);
        Set(_events.Pins);

        void Set(M6801TestPins pins) =>
            pins.Inputs[2] = (byte)((pins.Inputs[2] & ~5) | (clock ? 4 : 0) | (capture ? 1 : 0));
    }

    /// <summary>
    ///  Drives the interrupt and reset pins of both chips.
    /// </summary>
    /// <param name="signals">The asserted signals.</param>
    public void SetSignals(M6800Signals signals)
    {
        _eager.Signals = signals;
        _events.Signals = signals;
    }

    /// <summary>
    ///  Pulses both port 3 input strobes.
    /// </summary>
    public void Strobe()
    {
        _eager.StrobeInput();
        _events.StrobeInput();
    }

    /// <summary>
    ///  Resets both chips.
    /// </summary>
    public void Reset()
    {
        _eager.Reset();
        _events.Reset();
    }

    /// <summary>
    ///  Drives an asynchronous frame at E/16.
    /// </summary>
    /// <param name="value">The frame's eight data bits.</param>
    /// <param name="stop">Whether the stop bit is high.</param>
    public void Frame(byte value, bool stop)
    {
        SetLine(high: false);
        Run(16);
        for (int bit = 0; bit < 8; bit++)
        {
            SetLine((value & (1 << bit)) != 0);
            Run(16);
        }

        SetLine(stop);
        Run(16);
    }

    /// <summary>
    ///  Advances both chips, comparing CPU state, registers and pins after each clock.
    /// </summary>
    /// <param name="cycles">The number of E cycles.</param>
    public void Run(int cycles)
    {
        for (int i = 0; i < cycles; i++)
        {
            _eager.StepCycle();
            _events.StepCycle();
            if (!_eager.Processor.CaptureState().Equals(_events.Processor.CaptureState())
                || _eager.Counter != _events.Counter
                || _eagerSteps != _eventSteps
                || _eager.Pins.Strobes != _events.Pins.Strobes
                || !_eager.Pins.Outputs.AsSpan().SequenceEqual(_events.Pins.Outputs)
                || !_eager.Pins.Driven.AsSpan().SequenceEqual(_events.Pins.Driven))
            {
                Assert.Fail($"CPU, timer, or output mismatch at cycle {_eager.CycleCount}: PC ${_eager.Registers.PC:X4}/${_events.Registers.PC:X4}.");
            }

            for (ushort address = 0; address < 0x14; address++)
            {
                byte expected = _eager.Peek(address);
                byte actual = _events.Peek(address);
                if (expected != actual)
                {
                    Assert.Fail($"Register ${address:X2} at cycle {_eager.CycleCount}: expected ${expected:X2}, got ${actual:X2}.");
                }
            }
        }
    }
}
