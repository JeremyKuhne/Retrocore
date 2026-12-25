// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Numerics;

namespace Retrocore.Machines.Chips;

/// <summary>
///  A Texas Instruments TMS 9901 Programmable Systems Interface: 15 interrupt inputs with their masks and
///  prioritizer, 16 I/O ports, and a 14-bit interval timer, all reached through 32 CRU bits.
/// </summary>
/// <remarks>
///  <para>
///   Designed from the <i>TMS 9901 Programmable Systems Interface</i> data manual (July 1978), cited by section. The
///   CRU bits (Table 1) are addressed by the select lines S0-S4, given here as 0-31: bit 0 is the control bit, 0 for
///   interrupt mode and 1 for clock mode. In interrupt mode bits 1-15 read the INT1-INT15 pins and write their masks
///   (1 enables); in clock mode they read the clock read register (bits 1-14) and INTREQ (bit 15), and write the clock
///   register (bits 1-14), with a 0 written to bit 15 resetting the I/O ports (RST2). Bits 16-31 are P0-P15: reading
///   gives the pin, and writing outputs the bit and makes the port an output until a reset (§2.3).
///  </para>
///  <para>
///   Pins are given as levels, <see langword="true"/> for high. INT1-INT6 and P0-P6 are pins of their own; INT7-INT15
///   share the pins of P15-P7, INTn with P(22 - n) (§2.4, Table 4), so a port written as an output also drives that
///   interrupt input. An interrupt input is active low; INTn requests level n while its mask is set, and the lowest
///   level requested is the one INTREQ and IC0-IC3 give the processor (§2.2, Table 2). Inputs are taken at once, not
///   synchronized to φ.
///  </para>
///  <para>
///   The clock (§2.5) decrements once each 64 φ clocks, which <see cref="Advance"/> counts. Writing a clock bit sets
///   that bit of the clock register and restarts the decrementer from it; the clock interrupts only while the
///   register is not zero, and then takes level 3 in place of the INT3 pin. Reaching zero latches the level 3
///   request, which a write of either value to mask bit 3 in interrupt mode clears. The next decrement from zero
///   reloads the register's value and counts it at once, so the decrementer passes through as many states as the
///   register's value, zero included, and interrupts once each that many decrements. §3.3's example of 15,625
///   periods between interrupts for a register of 15,625 is the basis; §2.5's "the zero state is counted as any
///   other decrementer state" could also be read as one more. The clock read register follows the decrementer at
///   each decrement while not in clock mode, and holds still in clock mode.
///  </para>
///  <para>
///   Clock mode ends when bit 0 is written 0 or a bit above 15 is accessed. The select lines see the address bus on
///   memory cycles too, when the chip is not enabled, and one above 15 then makes only the timer "think" that it is out
///   of clock mode, and a decrement in the clocks counted next updates the clock read register (§2.5). The control bit
///   stays, as the TI-99/4A's own cassette routine reads the clock with <c>SBO 0</c> and <c>STCR</c>, whose memory
///   cycles have such values. A machine passes its memory addresses to <see cref="Select"/>.
///  </para>
/// </remarks>
public sealed class Tms9901
{
    /// <summary>
    ///  The φ clocks per decrement of the clock (§2.5).
    /// </summary>
    public const int ClocksPerDecrement = 64;

    /// <summary>
    ///  The level the clock interrupts at (§2.5).
    /// </summary>
    public const int ClockLevel = 3;

    // The pins as levels: bits 1-15 INT1-INT15, where INT7-INT15 are the pins P15-P7 share; bits 16-22 P0-P6.
    private const int MaximumClock = 0x3FFF;

    private uint _pins = uint.MaxValue;
    private uint _outputPins;
    private uint _outputPinLevels;
    private ushort _masks;
    private ushort _outputs;
    private ushort _outputLatch;
    private bool _clockMode;

    // Whether the select lines had more than 15 since the last count of clocks. Writing the control bit clears it.
    private bool _isSelectedPast;
    private int _clockRegister;
    private int _decrementer;
    private int _readRegister;
    private bool _clockInterrupt;
    private int _prescaler;

    /// <summary>
    ///  Creates a 9901 as RST1 leaves it.
    /// </summary>
    public Tms9901() => Reset();

    /// <summary>
    ///  Gets the level INTREQ and IC0-IC3 present: the lowest enabled interrupt that is active, 1 to 15, or
    ///  <see langword="null"/> while INTREQ is inactive (Table 2).
    /// </summary>
    public byte? InterruptLevel
    {
        get
        {
            if (_masks == 0)
            {
                return null;
            }

            int active = ActiveInterrupts & _masks;
            return active == 0 ? null : (byte)BitOperations.TrailingZeroCount(active);
        }
    }

    /// <summary>
    ///  Gets whether the chip is in clock mode.
    /// </summary>
    public bool IsClockMode => _clockMode;

    /// <summary>
    ///  Gets the clock register: the value the decrementer starts from, 0 when the clock is disabled.
    /// </summary>
    public int ClockRegister => _clockRegister;

    /// <summary>
    ///  Gets the decrementer.
    /// </summary>
    public int Decrementer => _decrementer;

    /// <summary>
    ///  Gets the ports written as outputs since the last reset, P0 in bit 0.
    /// </summary>
    public ushort OutputPorts => _outputs;

    /// <summary>
    ///  Gets the levels the ports drive, P0 in bit 0; only the ports in <see cref="OutputPorts"/> drive theirs.
    /// </summary>
    public ushort PortOutputs => _outputLatch;

    /// <summary>
    ///  Sets an interrupt input's pin level; INT7-INT15 are the pins of P15-P7.
    /// </summary>
    /// <param name="interrupt">The input, 1 to 15.</param>
    /// <param name="high">Whether the pin is high (inactive).</param>
    /// <exception cref="ArgumentOutOfRangeException">The input is not 1 to 15.</exception>
    public void SetInterruptPin(int interrupt, bool high)
    {
        ArgumentOutOfRangeException.ThrowIfLessThan(interrupt, 1);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(interrupt, 15);
        SetPin(interrupt, high);
    }

    /// <summary>
    ///  Sets several interrupt inputs' pin levels at once, bits 1-15 for INT1-INT15; inputs outside
    ///  <paramref name="mask"/> keep their levels.
    /// </summary>
    /// <param name="mask">Which inputs to set, bits 1-15 (bit 0 is ignored).</param>
    /// <param name="high">The levels for the inputs in <paramref name="mask"/>, bits 1-15 set where high.</param>
    public void SetInterruptPins(ushort mask, ushort high)
    {
        uint pinsMask = mask & 0xFFFEu;
        _pins = (_pins & ~pinsMask) | (high & pinsMask);
    }

    /// <summary>
    ///  Sets a port's input pin level, what an outside device drives while the port is an input.
    /// </summary>
    /// <param name="port">The port, 0 to 15.</param>
    /// <param name="high">Whether the pin is high.</param>
    /// <exception cref="ArgumentOutOfRangeException">The port is not 0 to 15.</exception>
    public void SetPortPin(int port, bool high)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(port);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(port, 15);
        SetPin(PortPin(port), high);
    }

    /// <summary>
    ///  Reads a CRU bit.
    /// </summary>
    /// <param name="select">The select lines S0-S4 as a bit number, 0 to 31.</param>
    /// <returns>The bit CRUIN gives (Table 1).</returns>
    /// <exception cref="ArgumentOutOfRangeException">The bit is not 0 to 31.</exception>
    public bool ReadBit(int select)
    {
        Access(select);
        return select switch
        {
            0 => _clockMode,
            <= 14 when _clockMode => ((_readRegister >> (select - 1)) & 1) != 0,
            15 when _clockMode => InterruptLevel is not null,
            <= 15 => Level(select),
            _ => Level(PortPin(select - 16))
        };
    }

    /// <summary>
    ///  Writes a CRU bit.
    /// </summary>
    /// <param name="select">The select lines S0-S4 as a bit number, 0 to 31.</param>
    /// <param name="value">The bit CRUOUT gives.</param>
    /// <exception cref="ArgumentOutOfRangeException">The bit is not 0 to 31.</exception>
    public void WriteBit(int select, bool value)
    {
        Access(select);
        int bit = 1 << (select & 15);
        switch (select)
        {
            case 0:
                _clockMode = value;
                _isSelectedPast = false;
                break;
            case <= 14 when _clockMode:
                _clockRegister = value ? _clockRegister | (bit >> 1) : _clockRegister & ~(bit >> 1);
                _decrementer = _clockRegister;
                _prescaler = 0;
                if (_clockRegister == 0)
                {
                    _clockInterrupt = false;
                }

                break;
            case 15 when _clockMode:
                if (!value)
                {
                    // RST2: every port back to an input (§2.3); the clock stays (§2.5). The manual names only the I/O
                    // pins as RST2's, so the masks stay too.
                    _outputs = 0;
                    _outputPins = 0;
                }

                break;
            case <= 15:
                _masks = (ushort)(value ? _masks | bit : _masks & ~bit);
                if (select == ClockLevel)
                {
                    _clockInterrupt = false;
                }

                break;
            default:
                uint pinBit = 1u << PortPin(select - 16);
                _outputs |= (ushort)bit;
                _outputPins |= pinBit;
                _outputLatch = (ushort)(value ? _outputLatch | bit : _outputLatch & ~bit);
                _outputPinLevels = value ? _outputPinLevels | pinBit : _outputPinLevels & ~pinBit;
                break;
        }
    }

    /// <summary>
    ///  Puts a value on the select lines without the chip enabled, as a memory cycle's A10-A14 do: one above 15 lets the
    ///  clock read register follow a decrement in the clocks that <see cref="Advance"/> counts next, though the chip stays
    ///  in clock mode (§2.5).
    /// </summary>
    /// <param name="select">The select lines as a bit number, 0 to 31.</param>
    /// <exception cref="ArgumentOutOfRangeException">The value is not 0 to 31.</exception>
    public void Select(int select)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(select);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(select, 31);
        if (select > 15) { _isSelectedPast = true; }
    }

    private void Access(int select)
    {
        Select(select);
        if (select > 15) { _clockMode = false; }
    }

    /// <summary>
    ///  Counts φ clocks, decrementing the clock once each <see cref="ClocksPerDecrement"/>.
    /// </summary>
    /// <param name="clocks">The clocks, not negative.</param>
    /// <exception cref="ArgumentOutOfRangeException">The count is negative.</exception>
    public void Advance(long clocks)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(clocks);
        ulong total = (ulong)_prescaler + (ulong)clocks;
        _prescaler = (int)(total & (ClocksPerDecrement - 1));
        bool isRead = !_clockMode || _isSelectedPast;
        _isSelectedPast = false;
        ulong decrements = total >> 6;
        if (decrements == 0)
        {
            return;
        }

        if (_clockRegister == 0)
        {
            _decrementer = (int)(((ulong)_decrementer - decrements) & MaximumClock);
        }
        else
        {
            // From zero the register's value is reloaded and counted at once, matching a start at _clockRegister.
            uint period = (uint)_clockRegister;
            uint start = _decrementer == 0 ? period : (uint)_decrementer;
            if (decrements < start)
            {
                _decrementer = (int)(start - (uint)decrements);
            }
            else
            {
                _clockInterrupt = true;
                uint remainder = (uint)((decrements - start) % period);
                _decrementer = remainder == 0 ? 0 : (int)(period - remainder);
            }
        }

        if (isRead)
        {
            _readRegister = _decrementer;
        }
    }

    /// <summary>
    ///  Applies RST1, the power-up reset: masks cleared, the clock disabled and every port an input (§2.6). This also
    ///  puts the chip in interrupt mode and clears the output latches, the decrementer and the read register, which
    ///  the manual leaves unstated.
    /// </summary>
    public void Reset()
    {
        _masks = 0;
        _outputs = 0;
        _outputLatch = 0;
        _outputPins = 0;
        _outputPinLevels = 0;
        _clockMode = false;
        _isSelectedPast = false;
        _clockRegister = 0;
        _decrementer = 0;
        _readRegister = 0;
        _clockInterrupt = false;
        _prescaler = 0;
    }

    // The active interrupt inputs, bits 1-15: low pins, with level 3 the clock's while it is enabled.
    private int ActiveInterrupts
    {
        get
        {
            uint effectiveLevels = (_pins & ~_outputPins) | (_outputPinLevels & _outputPins);
            int active = (int)(~effectiveLevels & 0xFFFEu);
            if (_clockRegister != 0)
            {
                active = (active & ~(1 << ClockLevel)) | (_clockInterrupt ? 1 << ClockLevel : 0);
            }

            return active;
        }
    }

    // The pin a port uses: P0-P6 their own, P7-P15 those of INT15-INT7.
    private static int PortPin(int port) => port <= 6 ? 16 + port : 22 - port;

    private void SetPin(int pin, bool high) =>
        _pins = high ? _pins | (1u << pin) : _pins & ~(1u << pin);

    // A pin's level: the port's output while it is one, otherwise what drives it from outside.
    private bool Level(int pin)
    {
        uint bit = 1u << pin;
        return (((_outputPins & bit) != 0 ? _outputPinLevels : _pins) & bit) != 0;
    }
}
