// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Cop400;

namespace Retrocore.Machines.Lisa;

/// <summary>
///  The keyboard's COP's pins, wired as <see cref="LisaCops"/> describes.
/// </summary>
public sealed class LisaKeyboardCopPins : ICop421Pins
{
    private readonly LisaCops _cops;

    /// <summary>
    ///  Wires the pins to the COPs' board.
    /// </summary>
    /// <param name="cops">The COPs.</param>
    internal LisaKeyboardCopPins(LisaCops cops) => _cops = cops;

    /// <inheritdoc/>
    public byte ReadL() => _cops.ReadKeyboardL();

    /// <inheritdoc/>
    public void WriteL(byte value, bool driven)
    {
    }

    /// <inheritdoc/>
    public byte ReadG() => _cops.ReadKeyboardG();

    /// <inheritdoc/>
    public void WriteG(byte value)
    {
    }

    /// <inheritdoc/>
    public void WriteD(byte value) => _cops.WriteKeyboardD(value);

    /// <inheritdoc/>
    public bool ReadSI() => false;

    /// <inheritdoc/>
    public void WriteSO(bool level) => _cops.WriteKeyboardSO(level);

    /// <inheritdoc/>
    public void WriteSK(bool level) => _cops.WriteKeyboardSK(level);
}
