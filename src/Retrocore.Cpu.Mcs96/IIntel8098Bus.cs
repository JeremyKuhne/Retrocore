// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.Mcs96;

/// <summary>
///  What an <see cref="Intel8098{TBus}"/> is connected to: its eight-bit memory bus and its input pins.
/// </summary>
public interface IIntel8098Bus
{
    /// <summary>
    ///  Reads a byte of an instruction or of data outside the processor.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The byte.</returns>
    byte Read(ushort address);

    /// <summary>
    ///  Writes a byte of data outside the processor.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="value">The byte.</param>
    void Write(ushort address, byte value);

    /// <summary>
    ///  Reads port 0's pins. The 8098 has the upper four.
    /// </summary>
    /// <returns>The pins' levels.</returns>
    byte ReadPort0();

    /// <summary>
    ///  Converts the voltage at an analog input.
    /// </summary>
    /// <param name="channel">The channel, 4 to 7 on the 8098.</param>
    /// <returns>The voltage, from 0 to 1023 at the reference's.</returns>
    int ReadAnalog(int channel);

    /// <summary>
    ///  Takes a byte that the serial port has sent, at the end of its last data bit.
    /// </summary>
    /// <param name="value">The byte.</param>
    void Transmit(byte value);
}
