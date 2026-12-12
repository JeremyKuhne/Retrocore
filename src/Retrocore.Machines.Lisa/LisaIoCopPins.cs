// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Cop400;

namespace Retrocore.Machines.Lisa;

/// <summary>
///  The I/O board's COP's pins, wired as <see cref="LisaCops"/> describes.
/// </summary>
public sealed class LisaIoCopPins : ICop421Pins
{
    private readonly LisaCops _cops;

    /// <summary>
    ///  Wires the pins to the COPs' board.
    /// </summary>
    /// <param name="cops">The COPs.</param>
    internal LisaIoCopPins(LisaCops cops) => _cops = cops;

    /// <inheritdoc/>
    public byte ReadL() => _cops.ReadIoL();

    /// <inheritdoc/>
    public void WriteL(byte value, bool driven) => _cops.WriteIoL(value);

    /// <inheritdoc/>
    public byte ReadG() => _cops.ReadIoG();

    /// <inheritdoc/>
    public void WriteG(byte value)
    {
    }

    /// <inheritdoc/>
    public void WriteD(byte value) => _cops.WriteIoD(value);

    /// <inheritdoc/>
    public bool ReadSI() => _cops.ReadIoSI();

    /// <inheritdoc/>
    public void WriteSO(bool level) => _cops.WriteIoSO(level);

    /// <inheritdoc/>
    public void WriteSK(bool level) => _cops.WriteIoSK(level);
}
