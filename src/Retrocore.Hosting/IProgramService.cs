// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Machines;

namespace Retrocore.Hosting;

/// <summary>
///  How a launched program goes into a machine and how the debugger maps it: its load address and area, the SDK's
///  ROM sources and the code the machine loads itself, the model its documentation names, how its macros debug,
///  and the characters its memory shows.
/// </summary>
internal interface IProgramService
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
    ///  Gets the name a routine's documentation uses for this machine's model in conditional sections.
    /// </summary>
    string ContractModel { get; }

    /// <summary>
    ///  Gets the characters the machine's text screen shows for its bytes, for memory views; null when the
    ///  debugger cannot draw them.
    /// </summary>
    ICharacterSet? CharacterSet { get; }

    /// <summary>
    ///  Copies a program into RAM.
    /// </summary>
    /// <param name="address">The load address.</param>
    /// <param name="bytes">The program.</param>
    /// <exception cref="ArgumentException">The program does not fit in RAM.</exception>
    void Load(int address, ReadOnlySpan<byte> bytes);

    /// <summary>
    ///  Adds the modules for the SDK's sources of the machine's ROMs.
    /// </summary>
    /// <param name="debug">The session's modules.</param>
    /// <param name="directory">The SDK ROM source directory, or null for the copy beside the host.</param>
    void AddSdkModules(DebugInfo debug, string? directory);

    /// <summary>
    ///  Adds modules for code the machine has loaded since the last call, such as the drivers an operating system
    ///  relocates as it boots. The session calls it while running and at each stop, so it must be cheap when
    ///  nothing has changed.
    /// </summary>
    /// <param name="debug">The session's modules.</param>
    /// <returns>Whether it added any, so that source breakpoints bind again.</returns>
    bool AddLoadedModules(DebugInfo debug);

    /// <summary>
    ///  Gets whether a launched source's single-statement macros debug as their call line.
    /// </summary>
    /// <param name="dialect">The source's dialect.</param>
    /// <returns>Whether to collapse them.</returns>
    bool CollapsesMacros(AssemblyDialect? dialect);
}
