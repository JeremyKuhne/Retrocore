// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;

namespace Retrocore.Hosting;

/// <summary>
///  Where a program built for a processor loads, and how its source map debugs: what a launch needs of the processor
///  that runs the program, the machine's CPU or another that takes the bus, such as the SoftCard's Z80.
/// </summary>
internal interface IProgramLoader
{
    /// <summary>
    ///  Gets where a launched program loads when the launch gives no address.
    /// </summary>
    int DefaultLoadAddress { get; }

    /// <summary>
    ///  Gets the memory area a launched program and its source map live in.
    /// </summary>
    Enum ProgramArea { get; }

    /// <summary>
    ///  Copies a program into RAM.
    /// </summary>
    /// <param name="address">The load address.</param>
    /// <param name="bytes">The program.</param>
    /// <exception cref="ArgumentException">The program does not fit in RAM.</exception>
    void Load(int address, ReadOnlySpan<byte> bytes);

    /// <summary>
    ///  Gets whether a launched source's single-statement macros debug as their call line.
    /// </summary>
    /// <param name="dialect">The source's dialect.</param>
    /// <returns>Whether to collapse them.</returns>
    bool CollapsesMacros(AssemblyDialect? dialect);
}
