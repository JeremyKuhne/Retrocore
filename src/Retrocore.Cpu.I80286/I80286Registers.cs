// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I80286;

/// <summary>
///  The registers a program sees.
/// </summary>
public record struct I80286Registers
{
    /// <summary>
    ///  Gets or sets AX, the accumulator.
    /// </summary>
    public ushort AX { get; set; }

    /// <summary>
    ///  Gets or sets CX, the count.
    /// </summary>
    public ushort CX { get; set; }

    /// <summary>
    ///  Gets or sets DX, the data register.
    /// </summary>
    public ushort DX { get; set; }

    /// <summary>
    ///  Gets or sets BX, the base.
    /// </summary>
    public ushort BX { get; set; }

    /// <summary>
    ///  Gets or sets SP, the stack pointer.
    /// </summary>
    public ushort SP { get; set; }

    /// <summary>
    ///  Gets or sets BP, the base pointer.
    /// </summary>
    public ushort BP { get; set; }

    /// <summary>
    ///  Gets or sets SI, the source index.
    /// </summary>
    public ushort SI { get; set; }

    /// <summary>
    ///  Gets or sets DI, the destination index.
    /// </summary>
    public ushort DI { get; set; }

    /// <summary>
    ///  Gets or sets ES, the extra segment.
    /// </summary>
    public ushort ES { get; set; }

    /// <summary>
    ///  Gets or sets CS, the code segment.
    /// </summary>
    public ushort CS { get; set; }

    /// <summary>
    ///  Gets or sets SS, the stack segment.
    /// </summary>
    public ushort SS { get; set; }

    /// <summary>
    ///  Gets or sets DS, the data segment.
    /// </summary>
    public ushort DS { get; set; }

    /// <summary>
    ///  Gets or sets IP, the offset in CS of the next instruction byte to run.
    /// </summary>
    public ushort IP { get; set; }

    /// <summary>
    ///  Gets or sets the flags. The processor keeps only the bits it has, and in real mode clears IOPL and NT.
    /// </summary>
    public I80286Flags Flags { get; set; }
}
