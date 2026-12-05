// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Machines.Chips;

namespace Retrocore.Machines.OhioScientific;

/// <summary>
///  The basic 412A's onboard RAM, serial interface and PROM decoding.
/// </summary>
/// <remarks>
///  RAM is mirrored through <c>$EFFF</c>; the ACIA occupies <c>$FC00-$FCFF</c>, with register select on A0.
///  The first PROM answers <c>$FE00-$FEFF</c> and, without a second PROM, <c>$FF00-$FFFF</c>.
/// </remarks>
public sealed class Osi400Bus : IProcessorBus
{
    private readonly byte[] _ram = new byte[1024];
    private readonly byte[] _monitor;
    private readonly byte[] _upper;

    /// <summary>
    ///  Builds the bus.
    /// </summary>
    /// <param name="configuration">The interface configuration.</param>
    /// <param name="roms">The PROMs.</param>
    internal Osi400Bus(Osi400Configuration configuration, Osi400Roms roms)
    {
        _monitor = roms.Monitor.ToArray();
        _upper = roms.Upper.ToArray();
        Acia.CyclesPerCharacter = Osi400Timing.CyclesPerCharacter(configuration.BaudRate);
        Terminal = new(Acia, Osi400Timing.CyclesPerFrame);
        Pia = configuration.Pia ? new() : null;
    }

    /// <summary>
    ///  Gets the serial interface connected to the terminal.
    /// </summary>
    public Acia6850 Acia { get; } = new();

    /// <summary>
    ///  Gets the optional parallel interface.
    /// </summary>
    public Pia6821? Pia { get; }

    /// <summary>
    ///  Gets the external serial terminal.
    /// </summary>
    public SerialTerminal Terminal { get; }

    /// <summary>
    ///  Gets whether an interface requests an IRQ.
    /// </summary>
    public bool Interrupt => Acia.Interrupt || Pia?.InterruptA == true || Pia?.InterruptB == true;

    /// <inheritdoc/>
    public byte Read(ushort address) => Area(address) switch
    {
        Osi400MemoryArea.Ram => _ram[address & 0x03FF],
        Osi400MemoryArea.Acia => Acia.Read(address & 1),
        Osi400MemoryArea.Pia => RequiredPia.Read(address),
        Osi400MemoryArea.Monitor => _monitor[address & 0xFF],
        Osi400MemoryArea.UpperProm => _upper[address & 0xFF],
        _ => 0xFF
    };

    /// <inheritdoc/>
    public void Write(ushort address, byte value)
    {
        switch (Area(address))
        {
            case Osi400MemoryArea.Ram:
                _ram[address & 0x03FF] = value;
                break;
            case Osi400MemoryArea.Acia:
                Acia.Write(address & 1, value);
                break;
            case Osi400MemoryArea.Pia:
                RequiredPia.Write(address, value);
                break;
        }
    }

    /// <summary>
    ///  Reads without changing a device's state.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The value a read would see.</returns>
    public byte Peek(ushort address) => Area(address) switch
    {
        Osi400MemoryArea.Acia => Acia.Peek(address & 1),
        Osi400MemoryArea.Pia => RequiredPia.Peek(address),
        _ => Read(address)
    };

    /// <summary>
    ///  Gets the device or memory answering an address.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The memory area.</returns>
    public Osi400MemoryArea Area(ushort address) => address switch
    {
        <= 0xEFFF => Osi400MemoryArea.Ram,
        >= 0xFC00 and <= 0xFCFF => Osi400MemoryArea.Acia,
        >= 0xFD00 and <= 0xFDFF when Pia is not null => Osi400MemoryArea.Pia,
        >= 0xFE00 and <= 0xFEFF => Osi400MemoryArea.Monitor,
        >= 0xFF00 when _upper.Length != 0 => Osi400MemoryArea.UpperProm,
        >= 0xFF00 => Osi400MemoryArea.Monitor,
        _ => Osi400MemoryArea.None
    };

    /// <summary>
    ///  Loads a program without writing a physical RAM byte twice through a mirror.
    /// </summary>
    /// <param name="address">The first address.</param>
    /// <param name="bytes">The program.</param>
    /// <exception cref="ArgumentException">The program does not fit in distinct RAM bytes.</exception>
    public void Load(ushort address, ReadOnlySpan<byte> bytes)
    {
        if (bytes.Length > _ram.Length)
        {
            throw new ArgumentException("A program must fit in the 1 KB of physical RAM.", nameof(bytes));
        }

        for (int index = 0; index < bytes.Length; index++)
        {
            int target = address + index;
            if (target > ushort.MaxValue || Area((ushort)target) != Osi400MemoryArea.Ram)
            {
                throw new ArgumentException($"${target:X4} is not RAM.", nameof(bytes));
            }
        }

        for (int index = 0; index < bytes.Length; index++) { Write((ushort)(address + index), bytes[index]); }
    }

    /// <summary>
    ///  Loads one program after checking its sections and reserved storage use distinct physical RAM bytes.
    /// </summary>
    /// <param name="sections">The sections and the addresses at which they load.</param>
    /// <param name="reserved">No-output storage and the addresses it occupies.</param>
    /// <exception cref="ArgumentException">A range is outside RAM or aliases another range.</exception>
    public void LoadSections(
        IReadOnlyList<(int Address, ReadOnlyMemory<byte> Bytes)> sections,
        IReadOnlyList<(int Address, int Size)> reserved)
    {
        ArgumentNullException.ThrowIfNull(sections);
        ArgumentNullException.ThrowIfNull(reserved);
        Span<bool> used = stackalloc bool[_ram.Length];
        used.Clear();
        foreach ((int address, ReadOnlyMemory<byte> bytes) in sections)
        {
            ValidateSection(address, bytes.Length, used, nameof(sections));
        }

        foreach ((int address, int size) in reserved)
        {
            ValidateSection(address, size, used, nameof(reserved));
        }

        foreach ((int address, ReadOnlyMemory<byte> bytes) in sections)
        {
            Load((ushort)address, bytes.Span);
        }
    }

    private void ValidateSection(int address, int size, Span<bool> used, string parameter)
    {
        if (address is < 0 or > ushort.MaxValue || size < 0 || size > 0x10000 - address)
        {
            throw new ArgumentException("Program sections must fit in the address space.", parameter);
        }

        if (size > _ram.Length)
        {
            throw new ArgumentException("A program must fit in the 1 KB of physical RAM.", parameter);
        }

        for (int index = 0; index < size; index++)
        {
            int target = address + index;
            if (Area((ushort)target) != Osi400MemoryArea.Ram)
            {
                throw new ArgumentException($"${target:X4} is not RAM.", parameter);
            }

            int physical = target & 0x03FF;
            if (used[physical])
            {
                throw new ArgumentException(
                    $"Program sections occupy physical RAM ${physical:X4} more than once (at ${target:X4}).", parameter);
            }

            used[physical] = true;
        }
    }

    /// <summary>
    ///  Advances the serial interface and terminal one CPU cycle.
    /// </summary>
    internal void Tick()
    {
        Acia.Tick();
        Terminal.Tick();
    }

    private Pia6821 RequiredPia => Pia ?? throw new InvalidOperationException("The PIA is not fitted.");
}
