// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Apple2;

/// <summary>
///  What an Apple IIc has built in where the other models have slots: the disk port, two serial ports and the mouse
///  port.
/// </summary>
/// <remarks>
///  <para>
///   Built from Apple's manual [1 ch. 11 and app. B], the schematic 050-0093-A and the ROM. Each is where the
///   firmware's port of the same number would have a card: the serial ports at <c>$C098</c> and <c>$C0A8</c>, and the
///   IWM at <c>$C0E0</c>.
///  </para>
///  <para>
///   References: [1] <em>Apple IIc Technical Reference Manual</em>, second edition (Apple, 1989). [2] <em>The Apple IIc
///   Reference Manual</em>, volume 2 (Apple, 1984).
///  </para>
/// </remarks>
public sealed class Apple2cPorts
{
    // Half of the 14.318 MHz clock for the IWM: seven to a cycle, and an eighth in the long one that ends each line.
    private const int CyclesPerLine = 65;
    private const int IwmClocksPerCycle = 7;

    // How long a key stays down once a program has taken it, and the time before the next.
    private const int KeyCycles = 512;

    private readonly Apple2cSerialPort[] _serialPorts;
    private readonly IDevice[] _disks;
    private ulong _cycle;
    private int _keyTime;

    /// <summary>
    ///  Creates the ports.
    /// </summary>
    /// <param name="hasCrystal">Whether the serial ports have a crystal of their own.</param>
    internal Apple2cPorts(bool hasCrystal)
    {
        _serialPorts = [new(1, hasCrystal), new(2, hasCrystal)];
        Disks = new(Iwm, () => IwmTime, isAppleIIc: true);
        _disks = [.. Disks.Devices];
    }

    /// <summary>
    ///  Gets the disk controller.
    /// </summary>
    public Iwm Iwm { get; } = new();

    /// <summary>
    ///  Gets the disk port, with the built-in drive and the one outside.
    /// </summary>
    public DiskPort Disks { get; }

    /// <summary>
    ///  Gets the serial ports, port 1 first.
    /// </summary>
    public IReadOnlyList<Apple2cSerialPort> SerialPorts => _serialPorts;

    /// <summary>
    ///  Gets the mouse port, with the interrupts for the mouse and vertical blanking.
    /// </summary>
    public Apple2cMousePort Mouse { get; } = new();

    /// <summary>
    ///  Gets or sets whether the 80/40 switch above the keyboard is down, for 40 columns. Programs read it at
    ///  <c>$C060</c>; the hardware does nothing with it.
    /// </summary>
    public bool Is40Columns { get; set; }

    /// <summary>
    ///  Gets whether the IOU's interrupt switches are off, so that <c>$C05E</c> and <c>$C05F</c> switch double hi-res.
    /// </summary>
    public bool IsIouDisabled { get; private set; }

    /// <summary>
    ///  Gets the drives, then what is on the serial ports.
    /// </summary>
    internal IEnumerable<IDevice> Devices => [.. _disks, .. _serialPorts.Select(port => port.Device)];

    /// <summary>
    ///  Gets whether a key is down, which reads in bit 7 of <c>$C010</c>.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   A typed key goes down when its turn comes, and up again soon after a program takes it. The strobe line follows
    ///   it to serial port 2, whose 6551 can interrupt as it goes either way: the manual lists an interrupt as the strobe
    ///   is cleared [1 ch. 3], and the listing of the first ROM's handler [2 app. I] says that the program that takes
    ///   the key must cause Data Set Ready to clear.
    ///  </para>
    /// </remarks>
    internal bool IsKeyDown { get; private set; }

    /// <summary>
    ///  Gets whether another key can go down.
    /// </summary>
    internal bool IsKeyboardFree => !IsKeyDown && _keyTime == 0;

    /// <summary>
    ///  Gets whether any port pulls the interrupt request line.
    /// </summary>
    internal bool InterruptRequested =>
        Mouse.InterruptRequested || _serialPorts[0].Acia.Interrupt || _serialPorts[1].Acia.Interrupt;

    private ulong IwmTime => (_cycle * IwmClocksPerCycle) + (_cycle / CyclesPerLine);

    /// <summary>
    ///  Presses a key.
    /// </summary>
    internal void PressKey()
    {
        IsKeyDown = true;
        _keyTime = 0;
        _serialPorts[1].Acia.DataSetReady = true;
    }

    /// <summary>
    ///  Lets the key go soon, once a program has taken it.
    /// </summary>
    internal void KeyTaken()
    {
        if (IsKeyDown && _keyTime == 0) { _keyTime = KeyCycles; }
    }

    /// <summary>
    ///  Follows an access to <c>$C070</c>-<c>$C07F</c>, which clears vertical blanking's interrupt. A write from
    ///  <c>$C078</c> up turns the IOU's interrupt switches off or, at an odd address, on: the GLU does not see A1 or A2.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="write">Whether it is a write.</param>
    internal void AccessPaddles(ushort address, bool write)
    {
        Mouse.ClearBlank();
        if (write && (address & 8) != 0) { IsIouDisabled = (address & 1) == 0; }
    }

    /// <summary>
    ///  Reads one of the ports' registers, with what the read does.
    /// </summary>
    /// <param name="address">The address, <c>$C090</c>-<c>$C0FF</c>.</param>
    /// <param name="floatingBus">What nothing answers with.</param>
    /// <returns>The byte.</returns>
    internal byte Read(ushort address, byte floatingBus)
    {
        if (Serial(address) is { } port) { return port.Acia.Read(address); }
        if (address is < 0xC0E0 or > 0xC0EF) { return floatingBus; }
        byte value = Iwm.Read(address & 15, IwmTime);

        // The IWM answers only at the even addresses.
        return (address & 1) == 0 ? value : floatingBus;
    }

    /// <summary>
    ///  Reads one of the ports' registers, changing nothing. The IWM has none that can be read so.
    /// </summary>
    /// <param name="address">The address, <c>$C090</c>-<c>$C0FF</c>.</param>
    /// <param name="floatingBus">What nothing answers with.</param>
    /// <returns>The byte.</returns>
    internal byte Peek(ushort address, byte floatingBus) => Serial(address)?.Acia.Peek(address) ?? floatingBus;

    /// <summary>
    ///  Writes one of the ports' registers.
    /// </summary>
    /// <param name="address">The address, <c>$C090</c>-<c>$C0FF</c>.</param>
    /// <param name="value">The byte.</param>
    internal void Write(ushort address, byte value)
    {
        if (Serial(address) is { } port) { port.Acia.Write(address, value); }
        else if (address is >= 0xC0E0 and <= 0xC0EF) { Iwm.Write(address & 15, value, IwmTime); }
    }

    // The 6551s see A0 and A1 alone, below the A4 or A5 that picks one.
    private Apple2cSerialPort? Serial(ushort address) => (address & 0xF8) switch
    {
        0x98 => _serialPorts[0],
        0xA8 => _serialPorts[1],
        _ => null
    };

    /// <summary>
    ///  Advances the ports by a cycle.
    /// </summary>
    /// <param name="isBlankStarting">Whether vertical blanking starts now.</param>
    /// <returns>Whether another key can go down now.</returns>
    internal bool Tick(bool isBlankStarting)
    {
        _cycle++;
        if (isBlankStarting) { Mouse.VerticalBlank(); }
        Mouse.Tick();
        foreach (Apple2cSerialPort port in _serialPorts) { port.Tick(); }
        if (_keyTime == 0 || --_keyTime > 0) { return false; }
        if (!IsKeyDown) { return true; }
        IsKeyDown = false;
        _serialPorts[1].Acia.DataSetReady = false;
        _keyTime = KeyCycles;
        return false;
    }

    /// <summary>
    ///  Answers the reset line, which leaves the disks and what is on the serial ports as they are.
    /// </summary>
    internal void Reset()
    {
        Iwm.Run(IwmTime);
        Iwm.Reset();
        foreach (Apple2cSerialPort port in _serialPorts) { port.Acia.Reset(); }
        Mouse.Reset();
        IsIouDisabled = false;
    }
}
