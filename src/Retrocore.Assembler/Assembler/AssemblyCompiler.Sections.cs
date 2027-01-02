// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Isa;

namespace Retrocore.Assembler;

internal static partial class AssemblyCompiler
{
    private static List<LayoutSection> CollectSections(
        AssemblyProject project,
        LayoutStatement[] statements,
        int statementCount,
        int sectionCount,
        int shrinkBudget,
        AssemblyOptions options,
        AssemblySymbols symbols,
        Dictionary<string, AssemblyStatement> declared,
        List<AssemblyError> errors,
        InstructionSet codes,
        List<InstructionSet>? cpuSettings)
    {
        List<LayoutSection> sections = [with(capacity: 1)];
        bool configured = project.DeclaredSections is { Count: > 0 };
        sections.Add(new(DefaultSectionName, options.Origin, options.ImageSize, line: 0, trim: configured || options.TrimDefaultSection));
        if (sectionCount == 0 && !configured)
        {
            LayoutSection section = sections[0];
            section.ShrinkBudget = shrinkBudget;
            sections[0] = section;
            return sections;
        }

        if (project.DeclaredSections is { } definitions)
        {
            foreach (AssemblySectionDefinition definition in definitions)
            {
                if (definition is null)
                {
                    throw new ArgumentException("Section definitions cannot contain null.", nameof(project));
                }

                if (FindSection(sections, definition.Name) >= 0)
                {
                    errors.Add(new(line: 0, $"Duplicate section '{definition.Name}'."));
                    continue;
                }

                LayoutSection section = new(
                    definition.Name,
                    definition.Origin ?? options.Origin,
                    definition.Size ?? 0,
                    line: 0,
                    definition);

                if (definition.DefineSymbols) { DeclareSectionSymbols(ref section, symbols, declared, errors); }
                sections.Add(section);
            }
        }

        int current = project.InitialSection is { } initial ? FindSection(sections, initial) : 0;
        if (current < 0) { current = 0; }
        for (int index = 0; index < statementCount; index++)
        {
            ref LayoutStatement statement = ref statements[index];
            if (statement.Kind == LayoutOperation.Section)
            {
                try
                {
                    AssemblyOperands operands = new(statement.EncodingOperand, statement.Line);
                    operands.MoveNext();
                    string name = operands.Current.ToString();
                    bool definition = operands.MoveNext();
                    int found = FindSection(sections, name);
                    if (found < 0 && definition && AssemblySyntax.IsPlainIdentifier(name))
                    {
                        LayoutSection section = new(name, origin: 0, size: 0, statement.Line, nativeStatement: statement.Line);
                        DeclareSectionSymbols(ref section, symbols, declared, errors);
                        found = sections.Count;
                        sections.Add(section);
                    }

                    statement.Section = found;
                    if (found >= 0)
                    {
                        current = found;
                        byte size = project.Statements[statement.Line].Ca65SectionAddressSize;
                        if (size != 0)
                        {
                            LayoutSection section = sections[current];
                            if (section.Ca65AddressSize != 0 && section.Ca65AddressSize != size)
                            {
                                errors.Add(new(statement.Line, $"Conflicting ca65 address sizes for segment '{name}'."));
                            }
                            else
                            {
                                section.Ca65AddressSize = size;
                                sections[current] = section;
                            }
                        }
                    }
                }
                catch (AssemblyError)
                {
                    // Layout reports malformed operands in source order alongside other pass-zero errors.
                    statement.Section = -1;
                }
            }
            else
            {
                statement.Section = current;
                InstructionSet selected = statement.CpuIndex == 0 || cpuSettings is null
                    ? codes
                    : cpuSettings[statement.CpuIndex];

                int shrink = ShrinkBytes(in statement, selected);
                if (shrink != 0)
                {
                    LayoutSection section = sections[current];
                    section.ShrinkBudget += shrink;
                    sections[current] = section;
                }
            }
        }

        return sections;
    }

    private static int ShrinkBytes(in LayoutStatement statement, InstructionSet codes)
    {
        if (statement.Kind != LayoutOperation.Instruction || statement.SourceOrder || statement.Form == OperandFormMatcher.NoForm)
        {
            return 0;
        }

        OperandForm form = codes.Forms[statement.Form];
        if (form.HasVariableSize) { return 2; }
        if (!statement.HasNarrowForm || statement.ForcesAbsolute || statement.ForcesZeroPage || statement.ForcesLong)
        {
            return 0;
        }

        if (!IsBanked(codes)) { return 1; }

        int smallest = form.Id;
        while (OperandFormMatcher.AvailableNarrowForm(codes, statement.Mnemonic, smallest) is int next and >= 0)
        {
            smallest = next;
        }

        return form.Size - codes.Forms[smallest].Size;
    }

    private static void CheckStatementBounds(
        LayoutStatement[] statements,
        int count,
        List<LayoutSection> sections,
        InstructionSet codes,
        List<InstructionSet>? cpuSettings,
        int addressSpace,
        bool banked,
        List<AssemblyError> errors)
    {
        List<AssemblyAddressRange>? dummyRanges = null;
        bool dummyOverlap = false;
        foreach (LayoutStatement statement in statements.AsSpan(0, count))
        {
            if (statement.Size == 0)
            {
                if (statement.Kind is LayoutOperation.DummyStart or LayoutOperation.DummyEnd or LayoutOperation.LogicalOrigin)
                {
                    dummyRanges?.Clear();
                    dummyOverlap = false;
                }

                continue;
            }

            // As in Layout, an instruction is bounded by its own CPU, and anything else by the widest in the source.
            InstructionSet own = cpuSettings is null ? codes : cpuSettings[statement.CpuIndex];
            int bankSize = AssemblyAddressRange.BankSize(own, statement.Kind);
            AssemblyAddressRange run = new(statement.Address, statement.Offset, statement.Size);
            bool instruction = statement.Kind == LayoutOperation.Instruction;
            if (instruction && run.CrossesBank(bankSize))
            {
                errors.Add(new(statement.Line, "Instruction crosses a program-counter bank boundary."));
                continue;
            }

            if (statement.Address < 0
                || statement.Size > AssemblyAddressRange.Capacity(
                    statement.Address, instruction ? InstructionEncoding.AddressSpace(own) : addressSpace, bankSize)
                || (!statement.IsDummy && statement.Size > sections[statement.Section].Capacity - statement.Offset))
            {
                errors.Add(new(statement.Line, "Statement exceeds the current section."));
            }
            else if (banked && statement.IsDummy && !dummyOverlap)
            {
                (AssemblyAddressRange first, AssemblyAddressRange second) = run.Split(bankSize);
                List<AssemblyAddressRange> ranges = dummyRanges ??= [];
                if (!TryAddDummyRange(ranges, first) || (second.Length != 0 && !TryAddDummyRange(ranges, second)))
                {
                    errors.Add(new(statement.Line, "Storage map overlaps itself after a program-bank wrap."));
                    dummyOverlap = true;
                }
            }
        }

        static bool TryAddDummyRange(List<AssemblyAddressRange> ranges, AssemblyAddressRange range)
        {
            if (ranges.Any(range.Overlaps)) { return false; }
            if (ranges.Count != 0 && ranges[^1].End == range.Address)
            {
                AssemblyAddressRange last = ranges[^1];
                ranges[^1] = last with { Length = last.Length + range.Length };
            }
            else
            {
                ranges.Add(range);
            }

            return true;
        }
    }

    private static int FindSection(List<LayoutSection> sections, string name)
    {
        for (int index = 0; index < sections.Count; index++)
        {
            if (sections[index].Name.Equals(name, StringComparison.Ordinal)) { return index; }
        }

        return -1;
    }

    private static void DeclareSectionSymbols(
        ref LayoutSection section,
        AssemblySymbols symbols,
        Dictionary<string, AssemblyStatement> declared,
        List<AssemblyError> errors)
    {
        section.SizeSymbol = DeclareSectionSymbol($"__{section.Name}_SIZE__", section.Line, symbols, declared, errors);
        section.LoadSymbol = DeclareSectionSymbol($"__{section.Name}_LOAD__", section.Line, symbols, declared, errors);
        section.RunSymbol = DeclareSectionSymbol($"__{section.Name}_RUN__", section.Line, symbols, declared, errors);
    }

    private static int DeclareSectionSymbol(
        string name,
        int line,
        AssemblySymbols symbols,
        Dictionary<string, AssemblyStatement> declared,
        List<AssemblyError> errors)
    {
        if (!declared.TryAdd(name, new(AssemblyStatementKind.Constant, ".equ", label: name)))
        {
            errors.Add(new(line, $"Compiler-defined symbol '{name}' cannot be redefined."));
        }

        return symbols.Declare(name);
    }

    private static Dictionary<int, int>? DeclareLayoutSymbols(
        Dictionary<string, int>? lines,
        AssemblySymbols symbols,
        Dictionary<string, AssemblyStatement> declared,
        List<AssemblyError> errors)
    {
        if (lines is null) { return null; }
        Dictionary<int, int> ids = [with(lines.Count)];
        foreach (KeyValuePair<string, int> pair in lines)
        {
            ids.Add(pair.Value, DeclareSectionSymbol(pair.Key, pair.Value, symbols, declared, errors));
        }

        return ids;
    }

    private static bool PlaceSections(
        List<LayoutSection> sections,
        int addressSpace,
        int maximumBankSize,
        List<AssemblyError> placementErrors)
    {
        bool changed = false;
        int precedingEnd = sections[0].Origin;
        for (int index = 0; index < sections.Count; index++)
        {
            LayoutSection section = sections[index];
            int previousOrigin = section.Origin;
            if (section.Definition is { } definition)
            {
                int preceding = precedingEnd;
                if (definition.Memory is { } memory)
                {
                    preceding = memory.Start;
                    for (int prior = index - 1; prior >= 0; prior--)
                    {
                        if (ReferenceEquals(sections[prior].Definition?.Memory, memory))
                        {
                            preceding = sections[prior].Origin + sections[prior].Size;
                            break;
                        }
                    }
                }

                int origin = definition.Origin ?? AlignAddress(preceding, definition.Alignment);
                int bound = definition.Memory?.End ?? addressSpace;
                int available = definition.Memory is null ? Math.Max(maximumBankSize, bound - origin) : bound - origin;
                int capacity = definition.Size ?? available;
                bool emptyEnd = definition.Memory is not null && capacity == 0 && origin == bound && section.Size == 0;
                if (origin < 0
                    || (origin >= addressSpace && !emptyEnd)
                    || capacity < 0
                    || (capacity == 0 && definition.Memory is null)
                    || capacity > available
                    || definition.RunOrigin >= addressSpace
                    || (definition.Origin is null && definition.Alignment > addressSpace))
                {
                    AssemblyError error = new(
                        section.Line,
                        $"Section '{section.Name}' must fit within the {AddressSpaceText(addressSpace)} address space.");

                    if (definition.Origin is not null || definition.RunOrigin >= addressSpace || definition.Alignment > addressSpace)
                    {
                        throw error;
                    }

                    // This predecessor's size or load cursor can still change; diagnose only the settled placement.
                    placementErrors.Add(error);
                    origin = 0;
                    capacity = definition.Size ?? addressSpace;
                }

                changed |= section.Origin != origin || section.Capacity != capacity;
                section.Origin = origin;
                section.RunOrigin = definition.RunOrigin ?? origin;
                section.Capacity = capacity;
                section.Provisional = definition.Memory is { Resolved: false };
            }

            precedingEnd = section.Origin == previousOrigin && section.LoadCursor is int cursor
                ? cursor : section.Origin + section.Size;

            sections[index] = section;
        }

        for (int index = 0; index < sections.Count; index++)
        {
            LayoutSection section = sections[index];
            section.Address = section.RunOrigin;
            section.RunAddress = section.RunOrigin;
            section.Logical = false;
            section.PaddingMayShrink = false;
            section.Offset = 0;
            section.UsedSize = 0;
            sections[index] = section;
        }

        return changed;
    }

    // Replay byte counts and CPU selection, not the logical addresses: a relocation can wrap elsewhere.
    private static bool MapSectionLoads(
        List<LayoutSection> sections,
        ReadOnlySpan<LayoutStatement> statements,
        InstructionSet codes,
        List<InstructionSet>? cpuSettings,
        int imageBankSize)
    {
        for (int index = 0; index < sections.Count; index++)
        {
            LayoutSection section = sections[index];
            section.LoadAddress = section.Origin;
            section.PaddingBankSize = imageBankSize;
            section.LoadRanges?.Clear();
            sections[index] = section;
        }

        foreach (ref readonly LayoutStatement statement in statements)
        {
            if (statement.IsDummy || statement.Size == 0) { continue; }

            LayoutSection section = sections[statement.Section];
            InstructionSet set = cpuSettings is null ? codes : cpuSettings[statement.CpuIndex];
            section.PaddingBankSize = AssemblyAddressRange.BankSize(set);
            AddLoad(ref section, statement.Offset, statement.Size, AssemblyAddressRange.BankSize(set, statement.Kind));
            sections[statement.Section] = section;
        }

        bool changed = false;
        for (int index = 0; index < sections.Count; index++)
        {
            LayoutSection section = sections[index];
            int padding = section.Size - section.UsedSize;
            if (padding > 0) { AddLoad(ref section, section.UsedSize, padding, section.PaddingBankSize); }
            changed |= section.LoadCursor != section.LoadAddress;
            section.LoadCursor = section.LoadAddress;
            sections[index] = section;
        }

        return changed;

        static void AddLoad(ref LayoutSection section, int offset, int size, int bankSize)
        {
            AssemblyAddressRange range = new(section.LoadAddress, offset, size);
            (AssemblyAddressRange first, AssemblyAddressRange second) = range.Split(bankSize);
            List<AssemblyAddressRange> ranges = section.LoadRanges ??= [];
            Append(ranges, first);
            if (second.Length != 0) { Append(ranges, second); }
            section.LoadAddress = AssemblyAddressRange.Advance(range.Address, size, bankSize);
        }

        static void Append(List<AssemblyAddressRange> ranges, AssemblyAddressRange range)
        {
            if (ranges.Count != 0 && ranges[^1].End == range.Address && ranges[^1].EndOffset == range.Offset)
            {
                AssemblyAddressRange last = ranges[^1];
                ranges[^1] = last with { Length = last.Length + range.Length };
            }
            else
            {
                ranges.Add(range);
            }
        }
    }

    // The next multiple of an alignment, or the end of the widest address space where that is past it.
    private static int AlignAddress(int address, int alignment) => (int)Math.Min(
        ((long)address + alignment - 1) / alignment * alignment,
        InstructionEncoding.MaximumAddressSpaceSize);

    private static bool RelativeAlignment(in LayoutStatement statement, in LayoutContext context) =>
        statement.Ca65Syntax || (context.SegmentRelative && !context.Logical);

    private static void SaveSection(List<LayoutSection> sections, int index, in LayoutContext context)
    {
        LayoutSection section = sections[index];
        section.Address = context.Address;
        section.RunAddress = context.RunAddress;
        section.Logical = context.Logical;
        section.PaddingMayShrink = context.PaddingMayShrink;
        section.Offset = context.Offset;
        section.UsedSize = Math.Max(section.UsedSize, context.Offset);
        sections[index] = section;
    }

    private static bool UpdateSectionSymbols(List<LayoutSection> sections, AssemblySymbols symbols)
    {
        bool changed = false;
        foreach (LayoutSection section in sections)
        {
            if (section.SizeSymbol == AssemblySymbols.Undeclared) { continue; }
            changed |= symbols.SetValue(section.SizeSymbol, section.UsedSize);
            changed |= symbols.SetLinkerAddress(section.LoadSymbol, section.Origin);
            changed |= symbols.SetLinkerAddress(section.RunSymbol, section.RunOrigin);
        }

        return changed;
    }

    private static void SelectSection(
        ref LayoutStatement statement,
        AssemblySymbols symbols,
        List<LayoutSection> sections,
        ref int current,
        ref LayoutContext context)
    {
        AssemblyOperands operands = new(statement.EncodingOperand, statement.Line);
        operands.MoveNext();
        ReadOnlyMemory<char> name = operands.Current;
        bool defining = operands.MoveNext();
        if (!AssemblySyntax.IsPlainIdentifier(name.Span) && !name.Span.SequenceEqual(DefaultSectionName))
        {
            throw new AssemblyError(statement.Line, ".section requires a name, origin and size.");
        }

        if (statement.Section < 0)
        {
            throw new AssemblyError(statement.Line, $"Unknown section '{name}'.");
        }

        LayoutSection selected = sections[statement.Section];
        if (defining)
        {
            if (selected.NativeStatement != statement.Line)
            {
                throw new AssemblyError(statement.Line, $"Duplicate section '{name}'.");
            }

            LayoutSection definition = SectionOperands(in statement, symbols, context.Address, context.AddressSpace, context.MaximumBankSize);
            selected.Origin = definition.Origin;
            selected.RunOrigin = definition.RunOrigin;
            selected.Capacity = definition.Capacity;
            selected.FillByte = definition.FillByte;
            selected.Trim = definition.Trim;
            selected.Address = selected.RunOrigin;
            selected.RunAddress = selected.RunOrigin;
            sections[statement.Section] = selected;
        }
        else if (selected.NativeStatement >= 0 && selected.Capacity == 0)
        {
            throw new AssemblyError(statement.Line, $"Section '{name}' has not been defined yet.");
        }

        SaveSection(sections, current, in context);
        current = statement.Section;
        selected = sections[current];
        context.Address = selected.Address;
        context.Offset = selected.Offset;
        context.Capacity = selected.Capacity;
        context.BoundsMayMove = selected.Definition is { Origin: null };
        context.PaddingMayShrink = selected.PaddingMayShrink;
        context.ShrinkBudget = selected.ShrinkBudget;
        context.NoOutput = selected.NoOutput;
        context.RunAddress = selected.RunAddress;
        context.SectionProvisional = selected.Provisional;
        context.Provisional = selected.Provisional && !selected.Logical;
        context.SegmentRelative = selected.Definition?.Memory is not null;
        context.Logical = selected.Logical;
        statement.NoOutput = selected.NoOutput;
    }
}
