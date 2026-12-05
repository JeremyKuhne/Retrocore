// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Osi;

/// <summary>
///  The Model 400's address decoding: its RAM, its ACIA, the optional PIA and its PROMs.
/// </summary>
/// <remarks>
///  <para>
///   The decoding is partial (OSI 400 manual, Table 1 and Diagram 1; the <i>Comprehensive Information Package II</i>,
///   page 62). Anything below <c>$F000</c> selects the RAM, whose 2102s see only A0-A9, so its 1 KB answers every
///   1 KB through <c>$EFFF</c>. The ACIA answers <c>$FC00-$FCFF</c>, with A0 its register select, and the PROM
///   <c>$FE00-$FFFF</c>, or, with the manual's split decoding, <c>$FE00-$FEFF</c> with a second PROM at
///   <c>$FF00-$FFFF</c>. The optional PIA decoder puts a PIA at <c>$FDxx</c>.
///   Nothing else answers: not <c>$F000-$FBFF</c>, nor <c>$F700</c>, where the 6800's monitor sets up a Model 500's
///   PIA at power-on.
///  </para>
///  <para>
///   That A0 and A1 are the PIA's register selects is an assumption: the manual leaves IC-A's wiring to each part's
///   applications note (page A-12), and A0 and A1 are a 6820's usual wiring.
///  </para>
///  <para>
///   A read that nothing answers sees <c>$FF</c>: the schematic pulls the data lines up through 4.7K resistors, and
///   the manual's construction steps fit them at IC-4 and test that the data lines idle high (steps 3 and 8). Writes
///   to the PROMs and to nothing are lost.
///  </para>
///  <para>
///   Neither interface interrupts the CPU. The schematic leaves the ACIA's IRQ output (pin 7) on an unconnected
///   pad, and the CPU's IRQ and NMI are pulled up and go only to the bus. That the PIA's IRQ outputs reach nothing is
///   an inference: the manual commits only the ten lines the 6820 and 6530 share to the board's foil, leaving the
///   others uncommitted (page A-12).
///  </para>
/// </remarks>
public sealed class Osi400Bus : IProcessorBus
{
    /// <summary>
    ///  The size of the RAM.
    /// </summary>
    public const int RamSize = 0x400;

    private readonly byte[] _ram = new byte[RamSize];
    private readonly byte[] _prom;
    private readonly byte[] _secondProm;

    /// <summary>
    ///  Builds the board.
    /// </summary>
    /// <param name="configuration">The baud rate and whether the PIA is fitted.</param>
    /// <param name="roms">The PROMs.</param>
    internal Osi400Bus(Osi400Configuration configuration, Osi400Roms roms)
    {
        _prom = roms.Prom.ToArray();
        _secondProm = roms.SecondProm.ToArray();
        Acia.CyclesPerCharacter = Osi400Timing.CyclesPerCharacter(configuration.BaudRate);
        Terminal = new(Acia, Osi400Timing.CyclesPerFrame);
        Pia = configuration.Pia ? new() : null;
    }

    /// <summary>
    ///  Gets the ACIA the terminal is connected to.
    /// </summary>
    public Acia6850 Acia { get; } = new();

    /// <summary>
    ///  Gets the PIA, or null when none is fitted. Its ports connect to nothing on the board.
    /// </summary>
    public Pia6821? Pia { get; }

    /// <summary>
    ///  Gets the serial terminal.
    /// </summary>
    public SerialTerminal Terminal { get; }

    /// <inheritdoc/>
    public byte Read(ushort address) => Area(address) switch
    {
        Osi400MemoryArea.Ram => _ram[address & (RamSize - 1)],
        Osi400MemoryArea.Acia => Acia.Read(address & 1),
        Osi400MemoryArea.Pia => Pia?.Read(address & 3) ?? 0xFF,
        Osi400MemoryArea.Prom => _prom[address & 0xFF],
        Osi400MemoryArea.SecondProm => _secondProm[address & 0xFF],
        _ => 0xFF
    };

    /// <inheritdoc/>
    public void Write(ushort address, byte value)
    {
        switch (Area(address))
        {
            case Osi400MemoryArea.Ram:
                _ram[address & (RamSize - 1)] = value;
                break;
            case Osi400MemoryArea.Acia:
                Acia.Write(address & 1, value);
                break;
            case Osi400MemoryArea.Pia:
                Pia?.Write(address & 3, value);
                break;
        }
    }

    /// <summary>
    ///  Reads without changing a device's state.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>What a read would see.</returns>
    public byte Peek(ushort address) => Area(address) switch
    {
        Osi400MemoryArea.Acia => Acia.Peek(address & 1),
        Osi400MemoryArea.Pia => Pia?.Peek(address & 3) ?? 0xFF,
        _ => Read(address)
    };

    /// <summary>
    ///  Gets what answers an address.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The memory area.</returns>
    public Osi400MemoryArea Area(ushort address) => (address >> 8) switch
    {
        < 0xF0 => Osi400MemoryArea.Ram,
        0xFC => Osi400MemoryArea.Acia,
        0xFD when Pia is not null => Osi400MemoryArea.Pia,
        0xFE => Osi400MemoryArea.Prom,
        0xFF => _secondProm.Length != 0 ? Osi400MemoryArea.SecondProm : Osi400MemoryArea.Prom,
        _ => Osi400MemoryArea.None
    };

    /// <summary>
    ///  RESET: the PIA, if fitted, resets with the CPU. The 6850 has no reset input, so the ACIA keeps its state
    ///  until a program writes a master reset.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   That the PIA's RESET is the CPU's is an assumption: the manual doesn't say which ten of IC-A's lines it
    ///   commits.
    ///  </para>
    /// </remarks>
    internal void Reset() => Pia?.Reset();

    /// <summary>
    ///  Advances the ACIA and the terminal one CPU cycle.
    /// </summary>
    internal void Tick()
    {
        Acia.Tick();
        Terminal.Tick();
    }
}
