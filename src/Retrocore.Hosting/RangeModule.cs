// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Documentation;
using Retrocore.Isa;

namespace Retrocore.Hosting;

/// <summary>
///  The part of a module's code in one range of addresses, tied to the memory area that range runs from: for a source
///  whose code is in two chips the memory map maps apart, such as the 64's BASIC, at <c>$A000</c> in its own chip and
///  at <c>$E000</c> in the kernal's; or whose parts are loaded into memory apart, such as Atari DOS and its menu.
/// </summary>
/// <remarks>
///  <para>
///   Each part applies only while its own chip is mapped, so a breakpoint on a line in either stops only while the
///   chip that holds the line is mapped. Parts in RAM apply while memory holds their bytes, as any source there does.
///   Names resolve through every part, as through the whole module, and its
///   address constants and documentation are the whole module's. Positions, entries and labels at an address are the
///   range's own, and a frame takes its routine from a part only at an address in the part's range; the label or
///   routine it takes is the whole module's nearest before it, which can be before the range, as for a routine that
///   runs on from one chip into the other.
///  </para>
/// </remarks>
/// <param name="inner">The whole module.</param>
/// <param name="result">The assembly the module reads, whose bytes say whether the range's code is in memory.</param>
/// <param name="area">The memory area the range runs from.</param>
/// <param name="start">The range's first address.</param>
/// <param name="end">The address after the range's last.</param>
internal sealed class RangeModule(IDebugModule inner, AssemblyResult result, Enum? area, int start, int end)
    : IDebugModule
{
    /// <inheritdoc/>
    public Enum? Area => area;

    /// <inheritdoc/>
    public DocumentationSet Documentation => inner.Documentation;

    /// <inheritdoc/>
    public IEnumerable<(string Name, long Value)> Labels => inner.Labels.Where(label => InRange(label.Value));

    /// <inheritdoc/>
    public IEnumerable<(string Name, long Value, IsaDescription Cpu, string? Path)> AddressConstants =>
        inner.AddressConstants;

    /// <inheritdoc/>
    public IEnumerable<uint> DataStatements => inner.DataStatements.Where(address => InRange(address));

    /// <inheritdoc/>
    public bool Covers(uint address) => InRange(address) && inner.Covers(address);

    /// <inheritdoc/>
    public bool DocumentsAt(IDebugMemory memory, uint address) =>
        InRange(address) && inner.DocumentsAt(memory, address);

    /// <inheritdoc/>
    public DebugPosition? Position(IDebugMemory memory, uint address) =>
        InRange(address) ? inner.Position(memory, address) : null;

    /// <inheritdoc/>
    public IEnumerable<uint> Entries(string path, int line) =>
        inner.Entries(path, line).Where(address => InRange(address));

    /// <inheritdoc/>
    public bool TryResolve(string name, out long value) => inner.TryResolve(name, out value);

    /// <inheritdoc/>
    public bool Spells(string name) => inner.Spells(name);

    /// <inheritdoc/>
    public bool IsInnerName(string name) => inner.IsInnerName(name);

    /// <inheritdoc/>
    public string? Label(uint address) => InRange(address) ? inner.Label(address) : null;

    /// <inheritdoc/>
    public bool LabelApplies(IDebugMemory memory, uint address) =>
        InRange(address) && inner.LabelApplies(memory, address);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   When most of the range's bytes are the assembly's.
    ///  </para>
    /// </remarks>
    public bool InMemory(IDebugMemory memory)
    {
        int held = 0, missed = 0;
        foreach (AssemblySection section in result.Sections)
        {
            ReadOnlySpan<byte> bytes = section.Bytes.Span;
            for (int offset = 0; offset < bytes.Length; offset++)
            {
                int address = section.Origin + offset;
                if (!InRange(address)) { continue; }
                if (memory.Peek((uint)address) == bytes[offset]) { held++; } else { missed++; }
            }
        }

        return held > missed;
    }

    private bool InRange(long address) => address >= start && address < end;
}
