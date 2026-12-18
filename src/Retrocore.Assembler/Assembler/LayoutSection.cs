// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Assembler;

/// <summary>
///  One section's placement and independent location counter for a compilation.
/// </summary>
internal struct LayoutSection
{
    /// <summary>
    ///  Creates a section.
    /// </summary>
    /// <param name="name">The section name.</param>
    /// <param name="origin">The CPU address of the section's first byte.</param>
    /// <param name="size">The fixed byte count.</param>
    /// <param name="line">The declaring statement index, or zero for the options' first section.</param>
    /// <param name="definition">Optional model placement and output settings.</param>
    /// <param name="nativeStatement">The defining .section statement, or -1 for model/options sections.</param>
    /// <param name="trim">Whether unused tail capacity is omitted.</param>
    internal LayoutSection(
        string name,
        int origin,
        int size,
        int line,
        AssemblySectionDefinition? definition = null,
        int nativeStatement = -1,
        bool trim = false)
    {
        Name = name;
        Origin = origin;
        Capacity = size;
        Line = line;
        RunOrigin = definition?.RunOrigin ?? origin;
        Definition = definition;
        NativeStatement = nativeStatement;
        Trim = definition?.Trim ?? trim;
        FillByte = definition?.FillByte ?? 0;
        SizeSymbol = LoadSymbol = RunSymbol = AssemblySymbols.Undeclared;
    }

    /// <summary>
    ///  Gets the section name.
    /// </summary>
    internal string Name { get; }

    /// <summary>
    ///  Gets the CPU address of the section's first byte.
    /// </summary>
    internal int Origin { get; set; }

    /// <summary>
    ///  Gets the fixed byte count.
    /// </summary>
    internal int Capacity { get; set; }

    /// <summary>
    ///  Gets the declaring statement index used for diagnostics.
    /// </summary>
    internal int Line { get; }

    /// <summary>
    ///  Gets the defining model metadata.
    /// </summary>
    internal AssemblySectionDefinition? Definition { get; }

    /// <summary>
    ///  Gets the defining native statement index, or -1.
    /// </summary>
    internal int NativeStatement { get; }

    /// <summary>
    ///  Gets or sets the initial logical address.
    /// </summary>
    internal int RunOrigin { get; set; }

    /// <summary>
    ///  Gets or sets the saved logical location counter.
    /// </summary>
    internal int Address { get; set; }

    /// <summary>
    ///  Gets or sets the saved underlying run cursor, independent of the active relocation.
    /// </summary>
    internal int RunAddress { get; set; }

    /// <summary>
    ///  Gets or sets whether the saved location counter is inside a .logicalorg region.
    /// </summary>
    internal bool Logical { get; set; }

    /// <summary>
    ///  Gets or sets the section's pending padding allowance when another section is selected in this pass.
    /// </summary>
    internal bool PaddingMayShrink { get; set; }

    /// <summary>
    ///  Gets or sets the saved section-relative offset.
    /// </summary>
    internal int Offset { get; set; }

    /// <summary>
    ///  Gets or sets used capacity from the current or previous pass.
    /// </summary>
    internal int UsedSize { get; set; }

    /// <summary>
    ///  Gets or sets whether this pass placed the section at a provisional address because its linker region's
    ///  start depends on layout that has not run yet.
    /// </summary>
    internal bool Provisional { get; set; }

    /// <summary>
    ///  Gets or sets the maximum transient bytes removable by address-width shrinking.
    /// </summary>
    internal int ShrinkBudget { get; set; }

    /// <summary>
    ///  Gets or sets whether unused capacity is omitted.
    /// </summary>
    internal bool Trim { get; set; }

    /// <summary>
    ///  Gets or sets the section gap and padding byte.
    /// </summary>
    internal byte FillByte { get; set; }

    /// <summary>
    ///  Gets whether this is a no-output section.
    /// </summary>
    internal readonly bool NoOutput => Definition?.NoOutput ?? false;

    /// <summary>
    ///  Gets the occupied address range.
    /// </summary>
    internal readonly int Size => Trim ? UsedSize : Capacity;

    /// <summary>
    ///  Gets or sets the load cursor from the preceding pass. It may wrap without adding a second range.
    /// </summary>
    internal int? LoadCursor { get; set; }

    /// <summary>
    ///  Gets or sets the current pass's physical load address.
    /// </summary>
    internal int LoadAddress { get; set; }

    /// <summary>
    ///  Gets or sets the program bank size of the final allocation, used for unused tail padding.
    /// </summary>
    internal int PaddingBankSize { get; set; }

    /// <summary>
    ///  Gets or sets a ca65 segment's explicit address size in bytes.
    /// </summary>
    internal byte Ca65AddressSize { get; set; }

    /// <summary>
    ///  Gets the address size of a location in this ca65 segment.
    /// </summary>
    internal readonly byte Ca65LocationSize => Ca65AddressSize != 0
        ? Ca65AddressSize
        : Name.Equals("ZEROPAGE", StringComparison.OrdinalIgnoreCase) ? (byte)1 : (byte)2;

    /// <summary>
    ///  Gets or sets the current pass's load ranges when banked placement is possible.
    /// </summary>
    internal List<AssemblyAddressRange>? LoadRanges { get; set; }

    /// <summary>
    ///  Gets the occupied load ranges, including linear sections without an explicit map.
    /// </summary>
    internal readonly IEnumerable<AssemblyAddressRange> Ranges => AssemblyAddressRange.Ranges(Origin, Size, LoadRanges);

    /// <summary>
    ///  Gets or sets the compiler-defined size symbol ID.
    /// </summary>
    internal int SizeSymbol { get; set; }

    /// <summary>
    ///  Gets or sets the compiler-defined load symbol ID.
    /// </summary>
    internal int LoadSymbol { get; set; }

    /// <summary>
    ///  Gets or sets the compiler-defined run symbol ID.
    /// </summary>
    internal int RunSymbol { get; set; }
}
