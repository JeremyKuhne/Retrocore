// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Machines.Apple3;

namespace Retrocore.Hosting;

/// <summary>
///  Tells whether code that the Apple III has loaded and relocated came from a source.
/// </summary>
internal static class LoadedCode
{
    // The end of the window that shows a bank.
    private const int WindowEnd = 0xA000;

    /// <summary>
    ///  Gets whether a bank holds the instructions of a source, assembled for the address the code is at.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Names alone don't tell: two drivers can have the same device name, and two modules the same procedure. Code
    ///   changes its data as it runs, SOS sets fields of a driver's DIB, and BASIC leaves a module's relocation tables
    ///   in memory, so only the instructions count, and nine in ten are enough, as a program can have changed some.
    ///  </para>
    /// </remarks>
    /// <param name="code">The assembly.</param>
    /// <param name="bus">The machine's memory.</param>
    /// <param name="bank">The bank.</param>
    /// <returns>Whether they match.</returns>
    internal static bool Matches(AssemblyResult code, Apple3Bus bus, byte bank)
    {
        ReadOnlySpan<byte> bytes = code.Sections[0].Bytes.Span;
        int instructions = 0;
        int same = 0;
        foreach (AssemblySourceMapEntry entry in code.SourceMap)
        {
            if (string.IsNullOrEmpty(entry.AddressMode)) { continue; }
            if (entry.Address + entry.Size > WindowEnd) { return false; }
            instructions++;
            bool held = true;
            for (int index = 0; held && index < entry.Size; index++)
            {
                held = bus.PeekBank(bank, (ushort)(entry.Address + index)) == bytes[entry.Offset + index];
            }

            if (held) { same++; }
        }

        return same * 10 >= instructions * 9;
    }
}
