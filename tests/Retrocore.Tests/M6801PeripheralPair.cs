// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6800;
using Retrocore.Perf;

namespace Retrocore.Tests;

/// <summary>
///  Runs the clocked and event-driven microcomputers with the same firmware, pins and register accesses.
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
    /// <param name="model">Which microcomputer to run.</param>
    /// <param name="seed">The seed for the instruction mix.</param>
    /// <param name="registerAccessInterval">The average number of instructions between peripheral accesses.</param>
    public M6801PeripheralPair(
        bool capture = false,
        M6800Model model = M6800Model.Mc6801,
        int seed = 6801,
        int registerAccessInterval = 0)
    {
        byte[] rom = new byte[model == M6800Model.Hd6301V1 ? 0x1000 : 0x800];
        Span<byte> program = rom.AsSpan(rom.Length - 0x800);
        Random random = new(seed);
        byte[] opcodes = [0x86, 0xC6, 0x8B, 0x88, 0x97, 0x96, 0xDC];
        program[0] = 0x8E; // LDS #$00FF
        program[2] = 0xFF;
        program[3] = 0x0E; // CLI
        for (int index = 4; index < 0x700; index += 2)
        {
            if (registerAccessInterval > 0 && random.Next(registerAccessInterval) == 0)
            {
                program[index] = random.Next(4) switch
                {
                    0 => 0x96, // LDAA direct
                    1 => 0x97, // STAA direct
                    2 => 0xDC, // LDD direct
                    _ => 0xDD // STD direct
                };

                program[index + 1] = (byte)random.Next(0x08, 0x14);
            }
            else
            {
                program[index] = opcodes[random.Next(opcodes.Length)];
                program[index + 1] = (byte)random.Next(0x80, 0xC0);
            }
        }

        program[0x700] = 0x7E; // JMP $F804
        program[0x701] = 0xF8;
        program[0x702] = 4;
        program[0x710..0x720].Fill(0x3B); // RTI
        for (int index = 0x7F0; index < 0x7FE; index += 2)
        {
            program[index] = 0xFF;
            program[index + 1] = (byte)(0x10 + index - 0x7F0);
        }

        program[0x7FE] = 0xF8;
        _eager = Create(events: false);
        _events = Create(events: true);
        _eager.Stepped = () => _eagerSteps++;
        _events.Stepped = () => _eventSteps++;

        M6801Microcomputer<RamBus, M6801TestPins> Create(bool events)
        {
            M6801TestPins pins = new() { HasCaptureInput = capture, ReportSerialInputChanges = events };
            pins.Inputs[2] = 0x0F;
            M6801Microcomputer<RamBus, M6801TestPins> chip = new(new RamBus(new byte[0x10000]), pins, rom, model);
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
