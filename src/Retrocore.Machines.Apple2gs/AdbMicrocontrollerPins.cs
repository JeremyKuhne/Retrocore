// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M740;
using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Apple2gs;

/// <summary>
///  What the keyboard microcontroller's ports connect to on the logic board: the <see cref="AdbGlu"/>, the Apple
///  Desktop Bus's line and the machine's reset line.
/// </summary>
/// <remarks>
///  <para>
///   The wiring is the logic board schematic's, sheet 5. Port 0 is the GLU's data; port 2's bits 0 to 3 choose one of
///   its registers and bit 4 is its strobe; bit 5 is the reset line, pulled low by a 0; bit 7 reads the bus's line,
///   which port 3's bit 3 pulls low. Port 3's bits 5 and 4 hold the lines of the game port's first two buttons for the
///   Open Apple and Option keys. Port 1 and port 3's bits 0 to 2, 6 and 7 are for a built-in keyboard, as in a
///   converted IIe, and read as they do without one.
///  </para>
///  <para>
///   No document gives the registers' numbers. They are read from what Apple's firmware does with each: it writes the
///   key at 0, the mouse's X at 2 and Y at 3, whether a key is down at 5, the modifiers at 6 and data at 7, each as
///   the strobe goes low, and reads the command at 1 and the flags at 4.
///  </para>
/// </remarks>
/// <param name="megaII">The Mega II, which has the registers and the buttons.</param>
/// <param name="bus">The Apple Desktop Bus.</param>
internal sealed class AdbMicrocontrollerPins(MegaII megaII, AdbBus bus) : IM50740Pins
{
    private const byte OpenApple = 0x20;
    private const byte Option = 0x10;
    private const byte Strobe = 0x10;
    private const byte ResetLine = 0x20;
    private const byte BusLine = 0x80;
    private const byte BusPull = 0x08;
    private readonly AdbGlu _glu = megaII.Adb;
    private readonly byte[] _levels = [0xFF, 0xFF, 0xFF, 0x00];
    private byte _command;
    private byte _mouseY;
    private bool _strobed;

    /// <summary>
    ///  Gets whether the reset line is pulled low.
    /// </summary>
    public bool HoldsReset { get; private set; }

    /// <summary>
    ///  Gets or sets whether the microcontroller runs ahead of the machine. The first thing it does that the machine can
    ///  see then waits for <see cref="Show"/>, and it must not run on.
    /// </summary>
    public bool IsAhead { get; set; }

    /// <summary>
    ///  Gets whether something waits for <see cref="Show"/>.
    /// </summary>
    public bool IsHolding { get; private set; }

    /// <summary>
    ///  Gets how many keys the firmware has given the 65C816.
    /// </summary>
    public int KeysSent { get; private set; }

    /// <inheritdoc/>
    public byte ReadPort(int port) => port switch
    {
        0 => (_levels[2] & Strobe) != 0 ? (byte)0xFF : ReadRegister(),
        1 => 0xFF,
        2 => (byte)(0x7F | (bus.Line ? BusLine : 0)),
        _ => 0x07
    };

    /// <inheritdoc/>
    public void WritePort(int port, byte value, byte outputs)
    {
        // Port 3 pulls its pins high for a 1, and the others theirs low for a 0.
        byte before = _levels[port];
        _levels[port] = (byte)(port == 3 ? value & outputs : value | ~outputs);
        if (port == 3) { bus.HostPullsLow = (_levels[3] & BusPull) != 0; }
        if (port < 2) { return; }

        _strobed = port == 2 && (before & ~_levels[2] & Strobe) != 0;
        if (IsAhead && IsSeen) { IsHolding = true; }
        else { Show(); }
    }

    /// <summary>
    ///  Does what the machine can see of the last write to a port.
    /// </summary>
    public void Show()
    {
        IsHolding = false;
        if (_strobed)
        {
            _strobed = false;
            StrobeRegister(_levels[0]);
        }

        HoldsReset = (_levels[2] & ResetLine) == 0;
        megaII.OpenApple = (_levels[3] & OpenApple) != 0;
        megaII.Option = (_levels[3] & Option) != 0;
    }

    /// <summary>
    ///  Takes the state of other pins, which hold nothing.
    /// </summary>
    /// <param name="other">The other pins.</param>
    public void CopyFrom(AdbMicrocontrollerPins other)
    {
        other._levels.CopyTo(_levels, 0);
        _command = other._command;
        HoldsReset = other.HoldsReset;
        KeysSent = other.KeysSent;
        _mouseY = other._mouseY;
        _strobed = false;
        IsHolding = false;
    }

    // Whether the machine can see the last write to a port.
    private bool IsSeen =>
        HoldsReset != ((_levels[2] & ResetLine) == 0)
            || megaII.OpenApple != ((_levels[3] & OpenApple) != 0)
            || megaII.Option != ((_levels[3] & Option) != 0)
            || (_strobed && (_levels[2] & 0x0F) switch
            {
                0 or 2 or 7 => true,
                1 => _glu.CommandFull,
                5 => _glu.AnyKeyDown != ((_levels[0] & 0x80) != 0),
                6 => _glu.Modifiers != _levels[0],
                _ => false
            });

    private void StrobeRegister(byte data)
    {
        switch (_levels[2] & 0x0F)
        {
            case 0:
                _glu.SendKey(data);
                KeysSent++;
                break;
            case 1: _command = _glu.TakeCommand(); break;
            case 2: _glu.SendMouse(data, _mouseY); break;
            case 3: _mouseY = data; break;
            case 5: _glu.AnyKeyDown = (data & 0x80) != 0; break;
            case 6: _glu.Modifiers = data; break;
            case 7: _glu.SendData(data); break;
        }
    }

    private byte ReadRegister() => (_levels[2] & 0x0F) switch
    {
        1 => _command,
        4 => ReadFlags(),
        _ => 0xFF
    };

    private byte ReadFlags()
    {
        int flags = 0;
        if (_glu.MouseFull) { flags |= 0x80; }
        if (_glu.CommandFull) { flags |= 0x40; }
        if (_glu.DataFull) { flags |= 0x20; }
        if (_glu.KeyWaiting) { flags |= 0x10; }
        return (byte)flags;
    }
}
