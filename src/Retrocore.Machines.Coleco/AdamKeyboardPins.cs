// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6800;

namespace Retrocore.Machines.Coleco;

/// <summary>
///  What the keyboard 6801's pins connect to: the key matrix and the network.
/// </summary>
public sealed class AdamKeyboardPins : IM6801Pins
{
    private readonly AdamNet _net;
    private readonly byte[] _down = new byte[AdamKeyboard.Rows];
    private int _rows = 0x1FFF;
    private int _typed = -1;
    private int _typedWith = -1;

    /// <summary>
    ///  Creates the pins on the network.
    /// </summary>
    /// <param name="net">The network.</param>
    internal AdamKeyboardPins(AdamNet net) => _net = net;

    /// <inheritdoc/>
    public bool HasCaptureInput => false;

    /// <inheritdoc/>
    public bool TrySubscribeSerialInput(Action<bool> changed) => _net.SubscribeSerialInput(changed);

    /// <inheritdoc/>
    public byte ReadPort(int port) => port switch
    {
        1 => Columns(),
        2 => (byte)(0x07 | (_net.Level ? 0x08 : 0)),
        _ => 0xFF
    };

    /// <inheritdoc/>
    public void WritePort(int port, byte value, byte driven)
    {
        byte level = (byte)(value | ~driven);
        switch (port)
        {
            case 2:
                _net.Drive(2, (level & 0x10) != 0);
                break;
            case 3:
                _rows = (_rows & 0x1F00) | level;
                break;
            case 4:
                _rows = ((level & 0x1F) << 8) | (_rows & 0xFF);
                break;
        }
    }

    /// <inheritdoc/>
    public void StrobeOutput()
    {
    }

    /// <summary>
    ///  Presses or releases a key.
    /// </summary>
    /// <param name="row">The row.</param>
    /// <param name="column">The column.</param>
    /// <param name="down">Whether it is down.</param>
    internal void SetKey(int row, int column, bool down) =>
        _down[row] = down ? (byte)(_down[row] | (1 << column)) : (byte)(_down[row] & ~(1 << column));

    /// <summary>
    ///  Releases every key.
    /// </summary>
    internal void ReleaseAll() => Array.Clear(_down);

    /// <summary>
    ///  Holds a typed key, apart from the keys pressed: alone, with another such as SHIFT, or none.
    /// </summary>
    /// <param name="key">The key, or null for none.</param>
    /// <param name="with">The key held with it, or null for none.</param>
    internal void SetTyped(AdamKey? key, AdamKey? with)
    {
        _typed = key is { } typed ? (int)typed : -1;
        _typedWith = with is { } other ? (int)other : -1;
    }

    // A key down in a selected (low) row pulls its column low.
    private byte Columns()
    {
        int columns = 0xFF;
        for (int row = 0; row < AdamKeyboard.Rows; row++)
        {
            if ((_rows & (1 << row)) == 0) { columns &= ~(_down[row] | Typed(row)); }
        }

        return (byte)columns;
    }

    // The columns in a row of the typed key and the one held with it.
    private int Typed(int row)
    {
        int columns = _typed >= 0 && _typed >> 3 == row ? 1 << (_typed & 7) : 0;
        if (_typedWith >= 0 && _typedWith >> 3 == row) { columns |= 1 << (_typedWith & 7); }
        return columns;
    }
}
