// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Isa;
using System.Globalization;

namespace Retrocore.Assembler;

/// <summary>
///  A managed build-time 6502 assembler with stabilized label layout and range-checked emission.
///  Instruction encodings are supplied by the CPU's canonical opcode definitions.
/// </summary>
/// <remarks>
///  <para>
///   Compilation first separates metadata from emitting statements, then repeats layout until addresses,
///   symbols and addressing modes stop changing, and only then writes bytes. Layout state belongs to this
///   compilation, never to the caller's editable syntax nodes.
///  </para>
///  <para>
///   Diagnostic positions in this engine are input-model statement indices. The facade translates them to
///   optional source locations; they are not necessarily physical source line numbers.
///  </para>
/// </remarks>
internal static partial class AssemblyCompiler
{
    private const int MaximumLayoutPasses = 32;

    // Matches the name AssemblySection used before sections could be declared.
    private const string DefaultSectionName = ".text";

    private const char AsciiMaximum = (char)sbyte.MaxValue;

    private const byte HighAsciiBit = 0x80;

    // After these passes an absolute encoding never shrinks, so widths only grow and layout must converge.
    private const int ShrinkingLayoutPasses = 8;

    /// <summary>
    ///  Assembles a padded ROM without executing external tools or introducing runtime dependencies.
    /// </summary>
    /// <param name="project">The typed assembly model.</param>
    /// <param name="options">The CPU and fixed-image options.</param>
    /// <param name="sets">Encoders keyed by CPU variant.</param>
    /// <param name="errors">Receives every independent statement error.</param>
    /// <param name="cancellationToken">The cancellation token.</param>
    /// <returns>The compiled image, or null when <paramref name="errors"/> received any error.</returns>
    /// <exception cref="AssemblyError">An error that prevents checking any further statements.</exception>
    /// <remarks>
    ///  <para>
    ///   Declarations and the first layout pass check every statement, skipping one that fails. Later passes
    ///   depend on complete addresses, so they run only when those checks succeed. Emission then checks every
    ///   statement again against final symbol values.
    ///  </para>
    /// </remarks>
    internal static AssemblyImage? Assemble(
        AssemblyProject project,
        AssemblyOptions options,
        IReadOnlyDictionary<string, InstructionSet> sets,
        List<AssemblyError> errors,
        CancellationToken cancellationToken)
    {
        // Sizing by labels rather than statements keeps the table off the large-object heap for ROM sources.
        int labels = 0;
        bool scoped = false;
        bool smart = false;

        // Only a change of dialect between statements resets local labels, so a single-dialect source starts there.
        AssemblyDialect dialect = project.Statements.Count == 0 ? AssemblyDialect.Native : project.Statements[0].Dialect;
        foreach (AssemblyStatement node in project.Statements)
        {
            if (node.Label is not null) { labels++; }
            if (!scoped) { scoped = node.Dialect != dialect || AssemblyNameResolver.RequiresResolution(node); }
            smart |= node.Ca65StatusSet is not null;
            dialect = node.Dialect;
        }

        AssemblyNameResolver? names = null;
        if (scoped)
        {
            names = AssemblyNameResolver.Resolve(project, options, sets, errors, cancellationToken);
            if (errors.Count != 0) { return null; }
            project = names.Project;
        }

        // Every name is declared before layout, so an expression recorded before its target is laid out
        // still refers to the symbol a later definition sets.
        AssemblySymbols symbols = new(labels);
        AssemblySymbols? smartConstants = smart ? new(labels) : null;
        try
        {
            AssemblyImage? image = Assemble(project, options, sets, symbols, labels, names?.Exports, errors, cancellationToken, smartConstants);
            if (image is not null) { names?.Publish(image); }
            return image;
        }
        finally
        {
            symbols.Programs.Release();
            smartConstants?.Programs.Release();
        }
    }

    /// <summary>
    ///  Assembles with a symbol table whose recorded programs the caller releases.
    /// </summary>
    /// <param name="project">The typed assembly model.</param>
    /// <param name="options">The CPU and fixed-image options.</param>
    /// <param name="sets">Encoders keyed by CPU variant.</param>
    /// <param name="symbols">The empty symbol table for this compilation.</param>
    /// <param name="symbolCapacity">The source declaration count.</param>
    /// <param name="exportNames">Optional plain-to-qualified export bindings.</param>
    /// <param name="errors">Receives every independent statement error.</param>
    /// <param name="cancellationToken">The cancellation token.</param>
    /// <param name="smartConstants">Source-order constants for smart masks, if the compilation uses them.</param>
    /// <returns>The compiled image, or null when <paramref name="errors"/> received any error.</returns>
    private static AssemblyImage? Assemble(
        AssemblyProject project,
        AssemblyOptions options,
        IReadOnlyDictionary<string, InstructionSet> sets,
        AssemblySymbols symbols,
        int symbolCapacity,
        Dictionary<string, string>? exportNames,
        List<AssemblyError> errors,
        CancellationToken cancellationToken,
        AssemblySymbols? smartConstants)
    {
        // Metadata directives consume model indices but do not occupy entries in the layout array.
        LayoutStatement[] statements = new LayoutStatement[project.Statements.Count];
        int statementCount = 0;
        Dictionary<string, AssemblyStatement> declared = new(symbolCapacity, StringComparer.Ordinal);
        HashSet<string> exports = [with(StringComparer.Ordinal)];

        // .global names are exported only when defined; an undefined one is an unused import in a single object.
        HashSet<string>? optionalExports = null;
        if (!sets.TryGetValue(options.Cpu, out InstructionSet? codes))
        {
            throw new AssemblyError(line: 0, $"Unknown CPU '{options.Cpu}'.");
        }

        AssemblyAlsoNames? alsoNames = AssemblyAlsoNames.Collect(project.Sources);

        // Each .set assignment's statement, by its version's name, for the historical names a version has.
        Dictionary<string, AssemblyStatement>? versions = null;
        bool declaredCpu = false;
        List<InstructionSet>? cpuSettings = null;
        byte cpuIndex = 0;
        IsaDecodeState immediateWidths = default;
        // With .smart, remember only explicit changes here; first layout applies them in source order.
        IsaDecodeState ca65Widths = smartConstants is null ? s_ca65DefaultWidths : default;
        List<(int Symbol, int Program, int Length, int Line, int Address, ExpressionAddressKind Location)>? smartEquates = null;
        List<AssemblyDiagnostic>? smartWarnings = null;
        if (smartConstants is not null)
        {
            smartEquates = [];
            smartWarnings = [];
            foreach (AssemblyStatement node in project.Statements)
            {
                if (node.Label is { } name) { smartConstants.Declare(name); }
            }
        }

        List<(int Line, byte CpuIndex)>? widthAssertions = null;
        int sectionCount = 0;
        bool noOutputRegions = false;
        for (int index = 0; index < project.Statements.Count; index++)
        {
            AssemblyStatement node = project.Statements[index];
            cancellationToken.ThrowIfCancellationRequested();
            int line = index;
            string? label = node.Label;

            // A duplicate still lays out, so references to the name do not add unresolved-symbol errors.
            if (label is not null)
            {
                bool variable = node.Kind == AssemblyStatementKind.Variable;
                if (declared.TryGetValue(label, out AssemblyStatement? previous))
                {
                    if (variable && previous.Kind == AssemblyStatementKind.Variable)
                    {
                        // The public definition is the last assignment, matching the published final value.
                        declared[label] = node;
                    }
                    else
                    {
                        errors.Add(new(line, variable || previous.Kind == AssemblyStatementKind.Variable
                            ? $"Duplicate symbol '{label}': a variable cannot also be a label or equate."
                            : $"Duplicate symbol '{label}'."));
                    }
                }
                else
                {
                    declared.Add(label, node);
                }

                // Each assignment defines its own immutable version, so layout passes still converge.
                if (variable && previous is null or { Kind: AssemblyStatementKind.Variable })
                {
                    label = symbols.DeclareVersion(label);
                    versions ??= [with(StringComparer.Ordinal)];
                    versions[label] = node;
                }

                int labelId = symbols.Declare(label);
                alsoNames?.Apply(node, labelId, symbols);
            }

            ReadOnlySpan<char> mnemonic = node.OperationMemory.Span;
            ReadOnlyMemory<char> operand = node.Operand.Memory;

            // The facade has already matched each kind to its operation text, so dispatch needs no directive list.
            if (node.Kind == AssemblyStatementKind.Cpu)
            {
                if (label is not null || !TryCpu(node.Operand.Text, sets, out InstructionSet? declaredCodes))
                {
                    errors.Add(new(line, "Expected '.cpu' naming a known CPU, such as Mos6502, 65SC02 or Z80."));
                    continue;
                }

                if (!declaredCpu)
                {
                    if (SelectsInitialInstructionSet(node.Dialect)) { codes = declaredCodes; }
                    declaredCpu = true;
                }

                if (!ReferenceEquals(codes, declaredCodes))
                {
                    cpuSettings ??= [codes];
                    int selected = cpuSettings.IndexOf(declaredCodes);
                    if (selected < 0)
                    {
                        selected = cpuSettings.Count;
                        cpuSettings.Add(declaredCodes);
                    }

                    cpuIndex = checked((byte)selected);
                }
                else
                {
                    cpuIndex = 0;
                }

                immediateWidths = default;
                continue;
            }

            if (node.Kind == AssemblyStatementKind.ImmediateWidth)
            {
                if (label is not null || !operand.IsEmpty)
                {
                    errors.Add(new(line, "An immediate-width directive takes no label or operand."));
                }
                else
                {
                    (widthAssertions ??= []).Add((line, cpuIndex));
                    bool ca65 = node.Dialect == AssemblyDialect.Ca65;
                    IsaDecodeState widths = ca65 ? ca65Widths : immediateWidths;
                    bool narrow = mnemonic[^1] == '8';
                    widths = mnemonic[1] is 'a' or 'A' ? widths with { M = narrow } : widths with { X = narrow };
                    if (ca65) { ca65Widths = widths; }
                    else { immediateWidths = widths; }
                }

                continue;
            }

            if (node.Kind == AssemblyStatementKind.Export)
            {
                try
                {
                    if (label is not null) { throw new AssemblyError(line, "An export cannot have an address label."); }
                    bool global = mnemonic.Equals(".global", StringComparison.OrdinalIgnoreCase);
                    foreach (ReadOnlyMemory<char> item in new AssemblyOperands(operand, line))
                    {
                        string name = item.ToString();
                        if (!AssemblySyntax.IsPlainIdentifier(item.Span))
                        {
                            throw new AssemblyError(line, $"Invalid or duplicate exported symbol '{name}'.");
                        }

                        // Repeating .global is harmless, and an .export of a .global name makes it required.
                        if (exports.Add(name))
                        {
                            if (global) { (optionalExports ??= [with(StringComparer.Ordinal)]).Add(name); }
                        }
                        else if (!global && optionalExports?.Remove(name) != true)
                        {
                            throw new AssemblyError(line, $"Invalid or duplicate exported symbol '{name}'.");
                        }
                    }
                }
                catch (AssemblyError error)
                {
                    errors.Add(error);
                }

                continue;
            }

            LayoutOperation operation = node.Kind switch
            {
                AssemblyStatementKind.Label => LayoutOperation.Label,
                AssemblyStatementKind.Instruction => LayoutOperation.Instruction,
                AssemblyStatementKind.Constant or AssemblyStatementKind.Variable => LayoutOperation.Constant,
                AssemblyStatementKind.Data => DataOperation(mnemonic),
                AssemblyStatementKind.Reserve => LayoutOperation.Reserve,
                AssemblyStatementKind.Origin => LayoutOperation.Origin,
                AssemblyStatementKind.Assertion => LayoutOperation.Assertion,
                AssemblyStatementKind.Section => LayoutOperation.Section,
                AssemblyStatementKind.Align => LayoutOperation.Align,
                AssemblyStatementKind.LogicalOrigin => LayoutOperation.LogicalOrigin,
                AssemblyStatementKind.DummyStart => LayoutOperation.DummyStart,
                AssemblyStatementKind.DummyEnd => LayoutOperation.DummyEnd,
                AssemblyStatementKind.Checksum => LayoutOperation.Checksum,
                _ => throw new AssemblyError(line, $"Unsupported directive '{mnemonic}'.")
            };

            IsaDecodeState statementWidths = node.Dialect switch
            {
                AssemblyDialect.Ca65 => ca65Widths,
                AssemblyDialect.Merlin => new(E: null, immediateWidths.M ?? true, immediateWidths.X ?? true),
                _ => immediateWidths
            };

            statements[statementCount++] = new(line, label, operation, operand)
            {
                Location = node.Location,
                CpuIndex = cpuIndex,
                Ca65AddressSize = node.Dialect == AssemblyDialect.Ca65 ? (byte)2 : (byte)0,
                ImmediateWidths = statementWidths,
                SourceOrder = (node.WidthPolicy ?? options.WidthPolicy) == AssemblyWidthPolicy.SourceOrder
            };

            if (smartConstants is not null && node.Dialect == AssemblyDialect.Ca65) { ca65Widths = default; }

            if (operation == LayoutOperation.Section) { sectionCount++; }
            noOutputRegions |= operation == LayoutOperation.DummyStart;
        }

        alsoNames?.ApplyExpanded(symbols);
        if (codes is null)
        {
            throw new AssemblyError(line: 0, "A known CPU is required.");
        }

        // The first .cpu can also select the instruction set of earlier statements.
        if (widthAssertions is not null)
        {
            foreach ((int line, byte index) in widthAssertions)
            {
                InstructionSet selected = cpuSettings is null ? codes : cpuSettings[index];
                if (!selected.Name.Equals("W65C816", StringComparison.OrdinalIgnoreCase))
                {
                    errors.Add(new(line, "Immediate-width directives require W65C816."));
                }
            }
        }

        // The widest CPU bounds sections and counters; each instruction is also bounded by its own CPU (see Layout).
        InstructionSet widest = codes;
        bool sizesByConstants = codes.Extensions?.SizesByConstants == true;
        if (IsBanked(codes)) { symbols.BankPcWidth = codes.PcWrapBits; }
        foreach (InstructionSet set in cpuSettings ?? [])
        {
            if (set.AddressBits > widest.AddressBits
                || (set.AddressBits == widest.AddressBits && set.PcWrapBits > widest.PcWrapBits))
            {
                widest = set;
            }

            if (IsBanked(set)) { symbols.BankPcWidth = Math.Max(symbols.BankPcWidth ?? 0, set.PcWrapBits); }
            sizesByConstants |= set.Extensions?.SizesByConstants == true;
        }

        smartConstants?.BankPcWidth = symbols.BankPcWidth;
        symbols.TrackLayoutConstants = sizesByConstants
            || (symbols.BankPcWidth.HasValue
                && project.Statements.Any(statement => statement.Dialect == AssemblyDialect.Ca65));

        int addressSpace = InstructionEncoding.AddressSpace(widest);
        int imageBankSize = AssemblyAddressRange.BankSize(widest);
        int maximumBankSize = symbols.BankPcWidth is int bits ? 1 << bits : 0;
        if (options.Origin >= addressSpace
            || options.ImageSize > addressSpace
            || (maximumBankSize == 0 && options.Origin > addressSpace - options.ImageSize))
        {
            throw new AssemblyError(
                line: 0,
                $"The image must fit the {widest.Name}'s {AddressSpaceText(addressSpace)} address space.");
        }

        // A .cpu declaration may follow instructions, so mnemonics and operand syntax resolve once the CPU is final.
        // Sets of one description share its operand forms; a .cpu of another family, such as the Z80 in a 6502
        // source, brings its own.
        OperandFormMatcher matcher = OperandFormMatcher.Get(codes.Description);
        OperandFormMatcher[]? matchers = cpuSettings?.Select(set => OperandFormMatcher.Get(set.Description)).ToArray();
        int shrinkBudget = 0;
        for (int index = 0; index < statementCount; index++)
        {
            ref LayoutStatement statement = ref statements[index];
            if (statement.Kind == LayoutOperation.Instruction)
            {
                InstructionSet selected = cpuSettings is null ? codes : cpuSettings[statement.CpuIndex];
                ResolveInstructionMnemonic(selected, project.Statements[statement.Line].OperationMemory.Span, ref statement);
                ClassifyOperand(selected, matchers?[statement.CpuIndex] ?? matcher, ref statement);
                shrinkBudget += ShrinkBytes(in statement, selected);
            }
        }

        // Keep previous-pass forward values until their declarations are visited again in the current pass.
        List<LayoutSection> sections = CollectSections(
            project,
            statements,
            statementCount,
            sectionCount,
            shrinkBudget,
            options,
            symbols,
            declared,
            errors,
            codes,
            cpuSettings);

        DeclareLinkerSymbols(project, symbols, declared, errors);
        if (project.Ca65ZeroPageImports is { } imports)
        {
            foreach (string import in imports) { symbols.DeclareZeroPageImport(import); }
        }

        Dictionary<int, int>? labelSizes = DeclareLayoutSymbols(project.LabelSizes, symbols, declared, errors);
        Dictionary<int, int>? smartSizes = DeclareSmartLayoutSymbols(project.LabelSizes, smartConstants);
        Dictionary<int, int>? smartOffsets = DeclareSmartLayoutSymbols(project.ScopeOffsets, smartConstants);
        Dictionary<int, int>? scopeOffsets = DeclareLayoutSymbols(project.ScopeOffsets, symbols, declared, errors);

        foreach (LayoutSection section in sections) { noOutputRegions |= section.NoOutput; }
        bool stable = false;
        bool needsBoundsCheck = false;
        List<(int Line, string Message)>? clamped = null;
        List<AssemblyError> placementErrors = [];
        IsaDecodeState smartWidths = s_ca65DefaultWidths;
        var smartLayout = smartConstants is null ? null : new (bool PcKnown, bool OutputKnown)[sections.Count];
        smartLayout?.AsSpan().Fill(value: (false, true));
        int smartClamps = 0;
        for (int pass = 0; pass < MaximumLayoutPasses; pass++)
        {
            placementErrors.Clear();
            bool changed = EvaluateLinkerValues(project, symbols, addressSpace, firstPass: pass == 0);
            changed |= PlaceSections(sections, addressSpace, maximumBankSize, placementErrors);
            bool allowShrink = pass < ShrinkingLayoutPasses;
            symbols.ResetBindings();

            int current = project.InitialSection is { } initial ? FindSection(sections, initial) : 0;
            if (current < 0) { current = 0; }
            LayoutContext context = new()
            {
                Address = sections[current].RunOrigin,
                AddressSpace = addressSpace,
                Capacity = sections[current].Capacity,
                BoundsMayMove = sections[current].Definition is { Origin: null },
                MaximumBankSize = maximumBankSize,
                ShrinkBudget = sections[current].ShrinkBudget,
                NoOutput = sections[current].NoOutput,
                RunAddress = sections[current].RunOrigin,
                SectionProvisional = sections[current].Provisional,
                Provisional = sections[current].Provisional,
                SegmentRelative = sections[current].Definition?.Memory is not null,
                LabelSizes = labelSizes,
                ScopeOffsets = scopeOffsets,
                DummyLine = -1
            };

            for (int index = 0; index < statementCount; index++)
            {
                cancellationToken.ThrowIfCancellationRequested();
                try
                {
                    ref LayoutStatement statement = ref statements[index];
                    InstructionSet selected = cpuSettings is null ? codes : cpuSettings[statement.CpuIndex];
                    if (statement.Ca65Syntax)
                    {
                        bool absoluteLocation = statement.Kind == LayoutOperation.LogicalOrigin
                            ? !statement.EncodingOperand.IsEmpty : context.Logical;

                        statement.Ca65AddressSize = absoluteLocation ? AbsoluteCa65Location : sections[current].Ca65LocationSize;
                    }

                    SetLocationKind(symbols, selected, statement.Ca65AddressSize);
                    int? absoluteAddress = null;
                    if (pass == 0 && smartConstants is not null && smartLayout is not null)
                    {
                        smartConstants.LocationKind = symbols.LocationKind;
                        smartConstants.Ca65OperandSizes = symbols.Ca65OperandSizes;
                        if (statement.Ca65Syntax)
                        {
                            IsaDecodeState asserted = statement.ImmediateWidths;
                            smartWidths = smartWidths with
                            {
                                M = asserted.M ?? smartWidths.M,
                                X = asserted.X ?? smartWidths.X
                            };

                            statement.ImmediateWidths = smartWidths;
                        }

                        absoluteAddress = smartLayout[current].PcKnown && context.Logical && !context.Provisional ? context.Address : null;
                    }

                    if (statement.Kind == LayoutOperation.Section)
                    {
                        if (context.DummyLine >= 0)
                        {
                            throw new AssemblyError(statement.Line, ".section is not allowed inside .dum.");
                        }

                        int previousAddress = statement.Address;
                        int previousOffset = statement.Offset;
                        SelectSection(ref statement, symbols, sections, ref current, ref context);
                        changed |= previousAddress != context.Address || previousOffset != context.Offset;
                        statement.Address = context.Address;
                        statement.Offset = context.Offset;
                        if (statement.Label is { } sectionLabel)
                        {
                            byte size = statement.Ca65Syntax ? sections[current].Ca65LocationSize : (byte)0;
                            SetLocationKind(symbols, selected, size);
                            changed |= symbols.SetLocation(sectionLabel, context.Address);
                        }
                    }
                    else
                    {
                        if (noOutputRegions)
                        {
                            bool dummy = context.DummyLine >= 0;
                            statement.NoOutput = dummy || context.NoOutput;
                            statement.IsDummy = dummy;
                        }

                        changed |= Layout(
                            ref statement,
                            selected,
                            matchers?[statement.CpuIndex] ?? matcher,
                            symbols,
                            project,
                            ref context,
                            allowShrink,
                            pass == 0);
                    }

                    if (pass == 0
                        && smartConstants is not null
                        && smartEquates is not null
                        && smartWarnings is not null
                        && smartLayout is not null)
                    {
                        if (smartLayout[current].OutputKnown
                            && context.DummyLine < 0
                            && smartOffsets?.TryGetValue(statement.Line, out int offsetId) == true)
                        {
                            smartConstants.SetValue(offsetId, statement.Offset);
                        }

                        // Ordinary layout must diagnose an invalid equate before the smart pass can see it.
                        TrackCa65Widths(
                            project.Statements[statement.Line],
                            statement.Line,
                            smartConstants,
                            smartEquates,
                            absoluteAddress,
                            selected.Name == "W65C816",
                            errors,
                            smartWarnings,
                            ref smartWidths);

                        int clamps = context.Clamped?.Count ?? 0;
                        if (statement.Kind != LayoutOperation.Section)
                        {
                            (bool pcKnown, bool outputKnown, bool sizeKnown) = clamps == smartClamps
                                ? Ca65LayoutStability(
                                    smartLayout[current].OutputKnown,
                                    RelativeAlignment(in statement, in context),
                                    in statement,
                                    selected,
                                    smartConstants,
                                    smartEquates,
                                    absoluteAddress,
                                    errors)
                                : (false, false, false);

                            smartLayout[current] = (pcKnown, outputKnown);
                            if (sizeKnown && smartSizes?.TryGetValue(statement.Line, out int sizeId) == true)
                            {
                                smartConstants.SetValue(sizeId, statement.Size);
                            }
                        }

                        smartClamps = clamps;
                        if (smartLayout[current].PcKnown
                            && statement.Kind == LayoutOperation.LogicalOrigin
                            && statement.Label is { } originLabel)
                        {
                            smartConstants.SetValue(smartConstants.Declare(originLabel), statement.Address, smartConstants.LocationKind);
                        }
                    }
                }
                catch (AssemblyError error) when (pass == 0)
                {
                    // The failed statement occupies nothing, so later statements still report their own errors.
                    errors.Add(error);
                }
            }

            SaveSection(sections, current, in context);
            needsBoundsCheck = context.RelaxedBounds;
            clamped = context.Clamped;
            if (context.DummyLine >= 0) { errors.Add(new(context.DummyLine, "Unterminated .dum region.")); }
            if (errors.Count != 0) { return null; }

            if (maximumBankSize != 0)
            {
                changed |= MapSectionLoads(sections, statements.AsSpan(0, statementCount), codes, cpuSettings, imageBankSize);
            }

            changed |= UpdateSectionSymbols(sections, symbols);
            changed |= UpdateMemorySymbols(project, sections, symbols);

            // Both symbol values and instruction widths must stabilize; either can move later labels.
            if (!changed)
            {
                stable = true;
                break;
            }
        }

        if (!stable)
        {
            throw new AssemblyError(line: 0, $"Assembly layout did not stabilize within {MaximumLayoutPasses} passes.");
        }

        // A .res or .org still behind the counter in the stable layout really is.
        foreach ((int line, string message) in clamped ?? []) { errors.Add(new(line, message)); }
        errors.AddRange(placementErrors);
        if (errors.Count != 0) { return null; }
        if (needsBoundsCheck || maximumBankSize != 0)
        {
            CheckStatementBounds(statements, statementCount, sections, codes, cpuSettings, addressSpace, maximumBankSize != 0, errors);
        }

        if (errors.Count != 0) { return null; }
        CheckSections(sections, addressSpace, errors);
        if (errors.Count != 0) { return null; }

        // Zero-initialized fixed images supply .org gaps and any unused tail padding.
        byte[][] images = new byte[sections.Count][];
        for (int index = 0; index < images.Length; index++)
        {
            LayoutSection section = sections[index];
            images[index] = section.NoOutput ? [] : new byte[section.Size];
            if (section.FillByte != 0) { images[index].AsSpan().Fill(section.FillByte); }
        }

        int scratchSize = 0;
        if (noOutputRegions)
        {
            foreach (LayoutStatement statement in statements.AsSpan(0, statementCount))
            {
                if (statement.NoOutput) { scratchSize = Math.Max(scratchSize, statement.Size); }
            }
        }

        byte[] scratch = scratchSize == 0 ? [] : new byte[scratchSize];
        symbols.ResetBindings();
        for (int index = 0; index < statementCount; index++)
        {
            cancellationToken.ThrowIfCancellationRequested();

            try
            {
                ref LayoutStatement statement = ref statements[index];
                InstructionSet selected = cpuSettings is null ? codes : cpuSettings[statement.CpuIndex];
                SetLocationKind(symbols, selected, statement.Ca65AddressSize);
                OperandFormMatcher selectedMatcher = matchers?[statement.CpuIndex] ?? matcher;
                Emit(
                    in statement, selected, selectedMatcher, symbols, statement.NoOutput ? scratch : images[statement.Section],
                    merlin: project.Statements[statement.Line].Dialect == AssemblyDialect.Merlin);
            }
            catch (AssemblyError error)
            {
                errors.Add(error);
            }
        }

        Dictionary<string, long> exported = new(exports.Count, StringComparer.Ordinal);
        foreach (string name in exports)
        {
            string target = exportNames is not null && exportNames.TryGetValue(name, out string? resolved) ? resolved : name;
            bool resolvedValue = symbols.TryGetValue(target.AsMemory(), out long value);
            if (!resolvedValue && optionalExports?.Contains(name) == true) { continue; }
            if (!resolvedValue || value is < int.MinValue or > int.MaxValue)
            {
                errors.Add(new(line: 0, $"Export '{name}' is unresolved or out of range."));
                continue;
            }

            exported.Add(name, value);
        }

        if (errors.Count != 0) { return null; }
        AssemblySection[] output = new AssemblySection[sections.Count];
        for (int index = 0; index < output.Length; index++)
        {
            output[index] = new(
                sections[index].Name,
                sections[index].Origin,
                sections[index].RunOrigin,
                sections[index].Size,
                images[index])
            {
                NonlinearLoadRanges = sections[index].LoadRanges is { Count: > 1 } ranges ? ranges.AsReadOnly() : null
            };
        }

        return new(output, exported, symbols.Snapshot(), declared, statements, statementCount, project)
        {
            AdditionalWarnings = smartWarnings,
            InstructionSets = cpuSettings is null ? [codes] : [.. cpuSettings],
            HistoricalNames = HistoricalNames(symbols, declared, versions)
        };
    }

    // Each historical name's definition, with the value the name has, or null when no definition has one.
    private static Dictionary<string, AssemblySymbol>? HistoricalNames(
        AssemblySymbols symbols,
        Dictionary<string, AssemblyStatement> declared,
        Dictionary<string, AssemblyStatement>? versions)
    {
        Dictionary<string, AssemblySymbol>? names = null;
        foreach ((string name, string target, string version, long value) in symbols.HistoricalSnapshot())
        {
            // A .set variable's old name is the version where it was documented.
            AssemblyStatement? definition = null;
            bool found = versions?.TryGetValue(version, out definition) == true || declared.TryGetValue(target, out definition);
            if (!found || definition is null) { continue; }
            bool constant = definition.Kind is AssemblyStatementKind.Constant or AssemblyStatementKind.Variable;
            names ??= [with(StringComparer.Ordinal)];
            names[name] = new(target, value, constant, exported: false, definition.Location);
        }

        return names;
    }

    /// <summary>
    ///  Distinguishes the data directives that share <see cref="AssemblyStatementKind.Data"/>.
    /// </summary>
    /// <param name="mnemonic">The directive in any case.</param>
    /// <returns>The directive's layout behavior.</returns>
    private static LayoutOperation DataOperation(ReadOnlySpan<char> mnemonic) => mnemonic.Length switch
    {
        5 when mnemonic.Equals(".WORD", StringComparison.OrdinalIgnoreCase) => LayoutOperation.Word,
        5 when mnemonic.Equals(".ADDR", StringComparison.OrdinalIgnoreCase) => LayoutOperation.Ca65Address,
        5 when mnemonic.Equals(".DBYT", StringComparison.OrdinalIgnoreCase) => LayoutOperation.BigEndianWord,
        5 => LayoutOperation.Byte,
        6 => LayoutOperation.Dword,
        8 when mnemonic.Equals(".FARADDR", StringComparison.OrdinalIgnoreCase) => LayoutOperation.FarAddress,
        _ => LayoutOperation.HighAscii
    };

    /// <summary>
    ///  Validates the stabilized physical ranges, independently of logical relocation.
    /// </summary>
    /// <param name="sections">The stabilized sections in declaration order.</param>
    /// <param name="addressSpace">The number of physical bus addresses.</param>
    /// <param name="errors">Receives an error at each later conflicting section.</param>
    private static void CheckSections(List<LayoutSection> sections, int addressSpace, List<AssemblyError> errors)
    {
        // Array.MaxLength, which the generator's .NET Standard 2.0 lacks.
        const int MaximumArrayLength = 0x7FFFFFC7;
        for (int later = 0; later < sections.Count; later++)
        {
            LayoutSection current = sections[later];
            if (current.Size == 0) { continue; }
            if (current.Definition?.Memory is not null && current.LoadRanges is { Count: > 1 })
            {
                errors.Add(new(current.Line, $"Section '{current.Name}' cannot wrap in a linear linker MEMORY region."));
                continue;
            }

            if (current.Ranges.Any(range => !range.Fits(addressSpace)))
            {
                errors.Add(new(current.Line, $"Section '{current.Name}' exceeds the CPU address space."));
                continue;
            }

            if (!current.NoOutput && current.Size > MaximumArrayLength)
            {
                errors.Add(new(current.Line, $"Section '{current.Name}' is too large to write."));
                continue;
            }

            if (current.LoadRanges is { Count: > 1 } ranges && OverlapsItself(ranges))
            {
                errors.Add(new(current.Line, $"Section '{current.Name}' overlaps itself after a program-bank wrap."));
                continue;
            }

            for (int earlier = 0; earlier < later; earlier++)
            {
                LayoutSection previous = sections[earlier];
                if (previous.Size == 0) { continue; }
                if (string.Equals(previous.Name, current.Name, StringComparison.Ordinal))
                {
                    errors.Add(new(current.Line, $"Duplicate section '{current.Name}'."));
                    break;
                }

                if (previous.Definition?.Memory is { } previousMemory
                    && current.Definition?.Memory is { } currentMemory
                    && !ReferenceEquals(previousMemory, currentMemory))
                {
                    continue;
                }

                if (current.Ranges.Any(range => previous.Ranges.Any(range.Overlaps)))
                {
                    errors.Add(new(current.Line, $"Section '{current.Name}' overlaps section '{previous.Name}'."));
                    break;
                }
            }
        }

        static bool OverlapsItself(List<AssemblyAddressRange> ranges)
        {
            for (int index = 1; index < ranges.Count; index++)
            {
                for (int earlier = 0; earlier < index; earlier++)
                {
                    if (ranges[index].Overlaps(ranges[earlier])) { return true; }
                }
            }

            return false;
        }
    }

    /// <summary>
    ///  Lays out one statement at the current location counter for this pass.
    /// </summary>
    /// <param name="statement">The statement, updated with its address, size and encoding.</param>
    /// <param name="codes">The CPU's instruction set.</param>
    /// <param name="matcher">The instruction set's operand forms.</param>
    /// <param name="symbols">Values known so far in this layout pass.</param>
    /// <param name="project">Original syntax, read only when reporting instruction errors.</param>
    /// <param name="context">The current counters, bounds and dummy-region state.</param>
    /// <param name="allowShrink">Whether an absolute encoding from the previous pass may become zero-page.</param>
    /// <param name="firstPass">Whether this is the first layout pass, which reports every independent error.</param>
    /// <returns>Whether a symbol value or the statement's layout changed.</returns>
    private static bool Layout(
        ref LayoutStatement statement,
        InstructionSet codes,
        OperandFormMatcher matcher,
        AssemblySymbols symbols,
        AssemblyProject project,
        ref LayoutContext context,
        bool allowShrink,
        bool firstPass)
    {
        int address = context.Address;
        int offset = context.Offset;
        int bankSize = AssemblyAddressRange.BankSize(codes, statement.Kind);
        bool boundsMayMove = context.BoundsMayMove || (context.DummyLine < 0 && context.PaddingMayShrink);
        bool changed = false;
        if (statement.Kind is LayoutOperation.LogicalOrigin or LayoutOperation.DummyStart or LayoutOperation.DummyEnd)
        {
            if (statement.Kind == LayoutOperation.DummyEnd)
            {
                if (context.DummyLine < 0 || statement.EncodingOperand.Length != 0)
                {
                    throw new AssemblyError(statement.Line, ".dend requires an open .dum and no operand.");
                }

                address = context.DummyAddress;
                context.Logical = context.DummyLogical;
                context.Provisional = context.SectionProvisional && !context.Logical;
                context.DummyLine = -1;
                statement.IsDummy = false;
            }
            else
            {
                if (statement.Kind == LayoutOperation.DummyStart && context.DummyLine >= 0)
                {
                    throw new AssemblyError(statement.Line, "Nested .dum regions are not supported.");
                }

                // An empty .logicalorg ends a logical region: the counter returns to the section's own address.
                int target = statement.Kind == LayoutOperation.LogicalOrigin && statement.EncodingOperand.IsEmpty
                    ? context.RunAddress
                    : Address(LayoutValue(ref statement, statement.EncodingOperand, symbols, address), context.AddressSpace, statement.Line);

                if (statement.Kind == LayoutOperation.LogicalOrigin)
                {
                    // An absolute .logicalorg address is meaningful even where the section's own address is not.
                    context.Logical = !statement.EncodingOperand.IsEmpty;
                    context.Provisional = context.SectionProvisional && !context.Logical;
                }

                if (statement.Kind == LayoutOperation.DummyStart)
                {
                    context.DummyAddress = address;
                    context.DummyLogical = context.Logical;
                    context.DummyLine = statement.Line;
                    context.DummyOffset = 0;
                    statement.IsDummy = true;
                }

                address = target;
            }

            context.Address = address;
            changed = statement.Address != address || statement.Offset != offset;
            statement.Address = address;
            statement.Offset = offset;
            statement.Size = 0;
            if (statement.Label is { } logicalLabel) { changed |= symbols.SetLocation(logicalLabel, address); }
            return changed;
        }

        if (statement.Kind == LayoutOperation.Constant)
        {
            statement.Address = address;
            statement.Offset = offset;
            int constantId = symbols.Declare(
                statement.Label ?? throw new AssemblyError(statement.Line, "Constant name is missing."));

            bool resolved = TryLayoutValue(ref statement, statement.EncodingOperand, symbols, address, out long constant, out ExpressionAddressKind kind);
            if (resolved)
            {
                changed = symbols.SetValue(constantId, constant, kind);
            }
            else if (kind.Ca65Size != 0)
            {
                changed = symbols.RecordAddressKind(constantId, kind);
            }

            if (symbols.TrackLayoutConstants)
            {
                bool fixedValue = resolved
                    && (statement.LiteralValue.HasValue
                        || symbols.Programs.IsLayoutIndependent(statement.ProgramStart, statement.ProgramLength, symbols));

                changed |= symbols.RecordLayoutConstant(constantId, fixedValue);
            }

            // A .set version becomes visible only after its own operand reads the previous version.
            symbols.Bind(constantId);
            return changed;
        }

        // A label in a provisionally placed section stays unknown, like a forward reference, so instruction
        // widths chosen this pass do not depend on an address the linker has not determined.
        if (!context.Provisional)
        {
            if (statement.Label is { } name) { changed = symbols.SetLocation(name, address); }
            if (context.ScopeOffsets?.TryGetValue(statement.Line, out int anchor) == true)
            {
                changed |= symbols.SetValue(anchor, context.DummyLine < 0 ? offset : context.DummyOffset);
            }
        }
        else if (statement.Ca65Syntax && statement.Label is { } unplaced)
        {
            changed = symbols.RecordAddressKind(symbols.Declare(unplaced), symbols.LocationKind);
        }

        // Data and assertions evaluate only at emission, which other errors skip. Checking them in the first
        // pass reports a .set variable read before its assignment alongside those errors.
        if (firstPass && symbols.HasVariables && DefersEvaluation(statement.Kind))
        {
            CheckVariableReads(in statement, symbols, address);
        }

        int length;
        int? encoding = null;
        switch (statement.Kind)
        {
            case LayoutOperation.Label: length = 0;
                break;
            case LayoutOperation.Origin:
                long target = LayoutValue(ref statement, statement.EncodingOperand, symbols, address);
                if (target < address)
                {
                    // Before instructions shrink to their final widths the counter can be ahead of where it ends up.
                    if (address - target > context.ShrinkBudget && !boundsMayMove)
                    {
                        throw new AssemblyError(statement.Line, ".org cannot overlap or move backwards.");
                    }

                    (context.Clamped ??= []).Add((statement.Line, ".org cannot overlap or move backwards."));
                    target = address;
                }

                if (target > context.AddressSpace)
                {
                    throw new AssemblyError(statement.Line, ".org exceeds the current section.");
                }

                length = (int)target - address;
                break;
            // Data length depends only on operand text, so later passes reuse the first pass's count.
            case LayoutOperation.Byte or LayoutOperation.HighAscii:
                length = (int)(statement.LiteralValue ??= DataLength(statement.EncodingOperand, statement.Line, allowStrings: true));
                break;
            case LayoutOperation.Word:
            case LayoutOperation.Ca65Address:
            case LayoutOperation.BigEndianWord:
                length = (int)(statement.LiteralValue ??= checked(
                    DataLength(statement.EncodingOperand, statement.Line, allowStrings: false) * 2));

                break;
            case LayoutOperation.Dword:
                length = (int)(statement.LiteralValue ??= checked(
                    DataLength(statement.EncodingOperand, statement.Line, allowStrings: false) * sizeof(uint)));

                break;
            case LayoutOperation.FarAddress:
                length = (int)(statement.LiteralValue ??= checked(
                    DataLength(statement.EncodingOperand, statement.Line, allowStrings: false) * 3));

                break;
            case LayoutOperation.Reserve:
                ReadOnlyMemory<char> reserveCount = ReserveOperands(statement.EncodingOperand, statement.Line, out _);
                long count = LayoutValue(ref statement, reserveCount, symbols, address);
                long remaining = context.DummyLine >= 0
                    ? AssemblyAddressRange.Capacity(address, context.AddressSpace, bankSize)
                    : context.Capacity - (long)offset;

                const string ReserveBounds = ".res exceeds the current section.";
                bool reserveMoves = context.DummyLine < 0 && boundsMayMove;
                bool provisionalWrap = count > remaining && CanShrinkPastWrap(count, remaining, in context);
                bool exceedsCapacity = !provisionalWrap && count > remaining + context.ShrinkBudget;
                if ((count < -(long)context.ShrinkBudget && !reserveMoves)
                    || (exceedsCapacity && !(reserveMoves && count <= context.AddressSpace - offset)))
                {
                    throw new AssemblyError(statement.Line, ReserveBounds);
                }

                if (count < 0 || provisionalWrap)
                {
                    (context.Clamped ??= []).Add((statement.Line, ReserveBounds));
                    count = 0;
                }

                length = (int)count;
                break;
            case LayoutOperation.Align:
                ReadOnlyMemory<char> alignmentOperand = ReserveOperands(statement.EncodingOperand, statement.Line, out _);
                long alignment = LayoutValue(ref statement, alignmentOperand, symbols, address);
                if (alignment <= 0 || alignment > context.AddressSpace || (alignment & (alignment - 1)) != 0)
                {
                    throw new AssemblyError(
                        statement.Line,
                        $".align requires a power-of-two alignment within the {AddressSpaceText(context.AddressSpace)} address space.");
                }

                // ca65 aligns the segment offset even while .org overrides the logical PC.
                bool relativeAlignment = RelativeAlignment(in statement, in context);
                int unaligned = relativeAlignment ? offset : address;
                int aligned = AlignAddress(unaligned, (int)alignment);
                if (alignment > 1 && aligned == InstructionEncoding.MaximumAddressSpaceSize)
                {
                    throw new AssemblyError(statement.Line, ".align reaches past the last address.");
                }

                length = aligned - unaligned;

                if (!relativeAlignment && bankSize != 0 && alignment > bankSize && length != 0)
                {
                    int toEnd = AssemblyAddressRange.BytesToBankEnd(address, bankSize);
                    int bankOrigin = AssemblyAddressRange.Advance(address, toEnd, bankSize);
                    if ((bankOrigin & (alignment - 1)) == 0)
                    {
                        length = toEnd;
                    }
                    else
                    {
                        (context.Clamped ??= []).Add(
                            (statement.Line, ".align cannot reach that alignment within the current program bank."));

                        length = 0;
                    }
                }

                break;
            case LayoutOperation.Checksum:
                if (statement.EncodingOperand.Length != 0 || statement.NoOutput)
                {
                    throw new AssemblyError(statement.Line, ".checksum requires file output and no operand.");
                }

                length = 1;
                break;
            case LayoutOperation.Assertion: length = 0;
                break;
            default:
                if (codes.HasOpcodePatterns)
                {
                    encoding = LayoutPattern(codes, matcher, ref statement, project, symbols, address, out length);
                    break;
                }

                int selected = SelectEncoding(codes, matcher, ref statement, symbols, project, address, allowShrink);
                encoding = selected;
                OperandForm selectedForm = codes.Forms[codes.Encodings[selected].Form];
                if (selectedForm.StateWidth != IsaStateWidth.Fixed)
                {
                    length = codes.Size(selected, statement.ImmediateWidths)
                        ?? throw new AssemblyError(
                            statement.Line,
                            selectedForm.StateWidth == IsaStateWidth.Accumulator
                                ? "The operand width depends on the M/X CPU mode; assert it with .a8 or .a16."
                                : "The operand width depends on the M/X CPU mode; assert it with .i8 or .i16.");

                    break;
                }

                RequireNativeForm(codes, selectedForm, statement.Line);
                length = codes.Postbytes is { } postbytes && selectedForm.HasPostbyte
                    ? LayoutPostbyteLength(postbytes, codes, selected, ref statement, symbols, address, allowShrink)
                    : codes.Size(selected);

                break;
        }

        // A 16-bit CPU's instructions stay within its own 64 KiB even when another CPU in the source reaches further.
        int addressSpace = statement.Kind == LayoutOperation.Instruction
            ? InstructionEncoding.AddressSpace(codes) : context.AddressSpace;

        int available = AssemblyAddressRange.Capacity(address, addressSpace, bankSize);
        if (context.DummyLine < 0) { available = Math.Min(available, context.Capacity - offset); }
        if (length < 0)
        {
            throw new AssemblyError(statement.Line, "Statement exceeds the current section.");
        }

        bool wrapPadding = statement.Kind is LayoutOperation.Origin or LayoutOperation.Reserve
            && CanShrinkPastWrap(length, available, in context);

        if (length > available)
        {
            const string BoundsError = "Statement exceeds the current section.";
            if (wrapPadding)
            {
                (context.Clamped ??= []).Add((statement.Line, BoundsError));
                length = 0;
            }
            else if (length > available + (long)context.ShrinkBudget
                && !(context.DummyLine < 0 && boundsMayMove && length <= context.AddressSpace - offset))
            {
                throw new AssemblyError(statement.Line, BoundsError);
            }

            context.RelaxedBounds = true;
        }

        changed |= statement.Address != address
            || statement.Offset != offset
            || statement.Size != length
            || statement.Encoding != encoding;

        statement.Address = address;
        statement.Offset = offset;
        statement.Size = length;
        if (context.LabelSizes is { } sizes && sizes.TryGetValue(statement.Line, out int sizeSymbol))
        {
            changed |= symbols.SetValue(sizeSymbol, length);
        }

        statement.Encoding = encoding;
        context.Address = AssemblyAddressRange.Advance(address, length, bankSize);
        if (context.DummyLine < 0)
        {
            context.PaddingMayShrink |= wrapPadding && length != 0;
            context.RunAddress = context.Logical
                ? AssemblyAddressRange.Advance(context.RunAddress, length, bankSize)
                : context.Address;

            context.Offset = offset + length;
        }
        else
        {
            context.DummyOffset += length;
        }

        return changed;
    }

    // An instruction shrinking by a byte at the seam can remove nearly a whole bank of apparent padding.
    private static bool CanShrinkPastWrap(long count, long available, in LayoutContext context)
    {
        long withoutWrap = count - context.MaximumBankSize;
        return context.MaximumBankSize != 0
            && context.ShrinkBudget > 0
            && withoutWrap >= -(long)context.ShrinkBudget
            && withoutWrap <= available + context.ShrinkBudget;
    }

    /// <summary>
    ///  Writes a stabilized statement, resolving every remaining expression against the final symbols.
    /// </summary>
    /// <param name="statement">The final address, size and addressing mode.</param>
    /// <param name="symbols">The final symbol values.</param>
    /// <param name="image">The fixed output buffer.</param>
    /// <param name="merlin">Whether Merlin's truncation rules apply to immediate operands.</param>
    private static void Emit(
        in LayoutStatement statement,
        InstructionSet codes,
        OperandFormMatcher matcher,
        AssemblySymbols symbols,
        byte[] image,
        bool merlin = false)
    {
        int start = statement.NoOutput ? 0 : statement.Offset;
        int offset = start;
        switch (statement.Kind)
        {
            case LayoutOperation.Label: case LayoutOperation.Origin: case LayoutOperation.Section:
            case LayoutOperation.LogicalOrigin: case LayoutOperation.DummyStart: case LayoutOperation.DummyEnd: return;
            // An unused constant must still fail if its expression never resolved during layout.
            case LayoutOperation.Constant: EmittedLayoutValue(in statement, statement.EncodingOperand, symbols);
                if (symbols.HasVariables && statement.Label is { } constantName)
                {
                    symbols.Bind(symbols.Declare(constantName));
                }

                return;
            case LayoutOperation.Assertion:
                ReadOnlyMemory<char> assertion = AssertionOperand(statement.EncodingOperand, statement.Line, out string? message);
                if (Value(assertion, symbols, statement.Address, statement.Line) == 0)
                {
                    throw new AssemblyError(statement.Line, $"Assembly assertion failed: {message ?? assertion.ToString()}");
                }

                return;
            case LayoutOperation.Reserve:
            case LayoutOperation.Align:
                ReserveOperands(statement.EncodingOperand, statement.Line, out ReadOnlyMemory<char> fillOperand);
                byte fill = !fillOperand.IsEmpty
                    ? Byte(Value(fillOperand, symbols, statement.Address, statement.Line), statement.Line) : (byte)0;

                image.AsSpan(offset, statement.Size).Fill(fill);
                return;
            case LayoutOperation.Checksum:
                byte checksum = 0;
                foreach (byte value in image.AsSpan(0, offset)) { checksum ^= value; }
                image[offset] = checksum;
                return;
            case LayoutOperation.Byte:
            case LayoutOperation.HighAscii:
            case LayoutOperation.Word:
            case LayoutOperation.Ca65Address:
            case LayoutOperation.Dword:
            case LayoutOperation.BigEndianWord:
            case LayoutOperation.FarAddress:
                // Apple II text sets bit 7 on every character, including numeric control codes.
                byte high = statement.Kind == LayoutOperation.HighAscii ? HighAsciiBit : (byte)0;
                int bankSize = AssemblyAddressRange.BankSize(codes);
                foreach (ReadOnlyMemory<char> expression in new AssemblyOperands(statement.EncodingOperand, statement.Line))
                {
                    if (AssemblySyntax.IsStringLiteral(expression.Span))
                    {
                        foreach (char character in expression.Span[1..^1])
                        {
                            image[offset++] = character <= AsciiMaximum
                                ? (byte)(character | high)
                                : throw new AssemblyError(statement.Line, "String literals must contain only ASCII characters.");
                        }

                        continue;
                    }

                    // The location counter advances for each data element, not only once per directive.
                    int elementAddress = AssemblyAddressRange.Advance(statement.Address, offset - start, bankSize);
                    long value = Value(expression, symbols, elementAddress, statement.Line);
                    if (statement.Kind is LayoutOperation.Byte or LayoutOperation.HighAscii)
                    {
                        image[offset++] = (byte)(Byte(value, statement.Line) | high);
                    }
                    else if (statement.Kind is LayoutOperation.Word or LayoutOperation.BigEndianWord or LayoutOperation.Ca65Address)
                    {
                        if (statement.Kind == LayoutOperation.Ca65Address && codes.Name == "W65C816")
                        {
                            value &= ushort.MaxValue;
                        }

                        int word = Word(value, statement.Line);

                        bool bigEndian = statement.Kind == LayoutOperation.BigEndianWord;
                        image[offset++] = (byte)(bigEndian ? word >> 8 : word);
                        image[offset++] = (byte)(bigEndian ? word : word >> 8);
                    }
                    else if (statement.Kind == LayoutOperation.FarAddress)
                    {
                        if (value is < 0 or > 0xFFFFFF)
                        {
                            throw new AssemblyError(statement.Line, "Operand is outside the 24-bit range.");
                        }

                        image[offset++] = (byte)value;
                        image[offset++] = (byte)(value >> 8);
                        image[offset++] = (byte)(value >> 16);
                    }
                    else
                    {
                        // As in ca65, a negative value emits its two's-complement form.
                        if (value is < int.MinValue or > uint.MaxValue)
                        {
                            throw new AssemblyError(statement.Line, "Operand is outside the 32-bit range.");
                        }

                        for (int part = 0; part < sizeof(uint); part++)
                        {
                            image[offset++] = (byte)(value >> (part * InstructionEncoding.BitsPerByte));
                        }
                    }
                }

                return;
        }

        if (codes.HasOpcodePatterns)
        {
            EmitPattern(in statement, codes, matcher, symbols, image.AsSpan(offset, statement.Size));
            return;
        }

        IsaEncoding encoding = codes.Encodings[statement.Encoding
            ?? throw new InvalidOperationException("An instruction must have a stabilized encoding before emission.")];

        // A split opcode, such as the Z80's DD CB d op, puts its last bytes after the operand bytes.
        OperandForm form = codes.Forms[encoding.Form];
        int first = offset;
        if (encoding.SplitAt == 0)
        {
            for (int index = 0; index < encoding.OpcodeLength; index++)
            {
                image[first + index] = encoding.OpcodeByte(index);
            }
        }
        else
        {
            for (int index = 0; index < encoding.OpcodeLength; index++)
            {
                image[first + encoding.OpcodeBytePosition(index, form.Size)] = encoding.OpcodeByte(index);
            }
        }

        if (form.FieldCount == 0) { return; }
        offset = first + encoding.OpcodeBytesBeforeOperands;
        if (form.StateWidth != IsaStateWidth.Fixed)
        {
            long value = Value(matcher.Expression(statement.EncodingOperand, form.Id), symbols, statement.Address, statement.Line);
            bool narrow = statement.Size - encoding.OpcodeLength == 1;
            if (merlin) { value &= narrow ? byte.MaxValue : ushort.MaxValue; }
            if (narrow)
            {
                image[offset] = Byte(value, statement.Line);
            }
            else
            {
                int word = Word(value, statement.Line);
                image[offset] = (byte)word;
                image[offset + 1] = (byte)(word >> InstructionEncoding.BitsPerByte);
            }

            return;
        }

        FieldContext fields = new(
            first + encoding.OpcodeBytePosition(encoding.OpcodeLength - 1, form.Size),
            statement.Address + statement.Size,
            statement.Address,
            codes,
            form,
            statement.Line,
            statement.ForcesAbsolute,
            statement.ForcesZeroPage,
            statement.Ca65Syntax);

        if (matcher.HasHoles(form.Id))
        {
            // Each hole holds one field, such as the displacement and value of LD [IX+d],n.
            Span<ReadOnlyMemory<char>> expressions = new ReadOnlyMemory<char>[OperandFormMatcher.MaximumHoles];
            int holes = matcher.Expressions(statement.EncodingOperand, form.Id, expressions);
            if (holes != form.FieldCount)
            {
                throw new AssemblyError(statement.Line, form.FieldMessage ?? $"Expected {form.FieldCount} operands.");
            }

            for (int output = 0; output < form.FieldCount; output++)
            {
                int field = form.EncodedFieldIndex(output);
                if (OperandForm.IsPostbyte(form.Field(field)))
                {
                    // A postbyte is the last field, as in the HD6309's OIM #$80,5,X.
                    EmitPostbyteField(
                        codes,
                        image.AsSpan(offset, first + statement.Size - offset),
                        form.Field(field),
                        in statement,
                        expressions[field],
                        symbols);

                    return;
                }

                long value = statement.HasNarrowForm && field == form.AddressField
                    ? EmittedLayoutValue(in statement, expressions[field], symbols, out ExpressionAddressKind kind)
                    : Value(expressions[field], symbols, statement.Address, statement.Line, out kind);

                offset = EmitField(image, offset, field, value, kind, in fields);
            }

            return;
        }

        ReadOnlyMemory<char> operand = matcher.Expression(statement.EncodingOperand, form.Id);
        if (form.FieldCount == 1)
        {
            OperandFieldKind singleField = form.Field(0);
            if (OperandForm.IsPostbyte(singleField))
            {
                EmitPostbyteField(
                    codes,
                    image.AsSpan(offset, statement.Size - encoding.OpcodeLength),
                    singleField,
                    in statement,
                    operand,
                    symbols);

                return;
            }

            // An address operand's layout expression is the emitted expression; other forms evaluate it here once.
            ExpressionAddressKind kind;
            long value = statement.HasNarrowForm
                ? EmittedLayoutValue(in statement, operand, symbols, out kind)
                : Value(operand, symbols, statement.Address, statement.Line, out kind);

            if (merlin
                && !IsBanked(codes)
                && singleField == OperandFieldKind.Byte
                && statement.EncodingOperand.Span.StartsWith("#", StringComparison.Ordinal))
            {
                value &= byte.MaxValue;
            }

            EmitField(image, offset, 0, value, kind, in fields);
            return;
        }

        // Check the count before evaluating, so a missing field reports the form's own message.
        AssemblyOperands counter = new(operand, statement.Line);
        int count = 0;
        while (counter.MoveNext()) { count++; }
        if (count != form.FieldCount)
        {
            throw new AssemblyError(statement.Line, form.FieldMessage ?? $"Expected {form.FieldCount} operands.");
        }

        AssemblyOperands parts = new(operand, statement.Line);
        for (int field = 0; field < form.FieldCount; field++)
        {
            parts.MoveNext();
            long value = Value(parts.Current, symbols, statement.Address, statement.Line, out ExpressionAddressKind kind);
            int position = form.ReverseFields ? offset + form.FieldOffset(field) : offset;
            int next = EmitField(image, position, field, value, kind, in fields);
            if (!form.ReverseFields) { offset = next; }
        }
    }


    /// <summary>
    ///  Writes one operand field.
    /// </summary>
    /// <param name="image">The output.</param>
    /// <param name="offset">Where the field starts.</param>
    /// <param name="fieldIndex">The field's index in source order.</param>
    /// <param name="value">The field's value: a target address for a relative field.</param>
    /// <param name="kind">The expression's address provenance.</param>
    /// <param name="fields">The instruction's opcode position, next address, byte order and line.</param>
    /// <returns>The offset after the field; an opcode field takes no operand byte.</returns>
    private static int EmitField(
        byte[] image,
        int offset,
        int fieldIndex,
        long value,
        ExpressionAddressKind kind,
        in FieldContext fields)
    {
        int line = fields.Line;
        OperandFieldKind field = fields.Form.Field(fieldIndex);
        if (IsBanked(fields.Codes))
        {
            string? error = BankedOperandError(
                fields.Codes, fields.Form, fieldIndex, fields.Address, kind, fields.ForcesAbsolute, fields.ForcesZeroPage, ref value, fields.Ca65Syntax);

            if (error is not null) { throw new AssemblyError(line, error); }
        }

        bool big = fields.Codes.Endianness == Endianness.Big;
        switch (field)
        {
            case OperandFieldKind.Byte or OperandFieldKind.Signature:
                image[offset] = Byte(value, line);
                return offset + 1;
            case OperandFieldKind.Relative8:
                long displacement = RelativeDisplacement(value, in fields);
                image[offset] = displacement is >= sbyte.MinValue and <= sbyte.MaxValue
                    ? unchecked((byte)displacement)
                    : throw new AssemblyError(line, "Branch target is outside the signed 8-bit range.");

                return offset + 1;
            case OperandFieldKind.SpecialPage:
                // An address in the instruction's own 8 KB, whose last page the instruction reaches with one byte.
                long page = InstructionEncoding.SpecialPage((uint)fields.Address);
                image[offset] = value >= page && value - page <= byte.MaxValue
                    ? (byte)(value - page)
                    : throw new AssemblyError(line, $"The special page is ${page:X4}-${page + byte.MaxValue:X4}.");

                return offset + 1;
            case OperandFieldKind.Displacement8:
                image[offset] = value is >= sbyte.MinValue and <= sbyte.MaxValue
                    ? unchecked((byte)value)
                    : throw new AssemblyError(line, "Displacement is outside the signed 8-bit range.");

                return offset + 1;
            case OperandFieldKind.BitNumber or OperandFieldKind.HighBitNumber:
                image[fields.OpcodeByte] |= value is >= 0 and < InstructionEncoding.BitsPerByte
                    ? (byte)(value << (field == OperandFieldKind.BitNumber ? OpcodeFieldShift : HighOpcodeFieldShift))
                    : throw new AssemblyError(line, "Bit number must be 0-7.");

                return offset;
            case OperandFieldKind.Restart:
                image[fields.OpcodeByte] |= value is >= 0 and <= RestartMask && (value & ~RestartMask) == 0
                    ? (byte)value
                    : throw new AssemblyError(line, "Restart address must be $00, $08, $10, $18, $20, $28, $30 or $38.");

                return offset;
            case OperandFieldKind.RestartNumber:
                image[fields.OpcodeByte] |= value is >= 0 and < InstructionEncoding.BitsPerByte
                    ? (byte)(value << OpcodeFieldShift)
                    : throw new AssemblyError(line, "Restart number must be 0-7.");

                return offset;
            case OperandFieldKind.Word or OperandFieldKind.Relative16:
                int word = field == OperandFieldKind.Word ? Word(value, line) : Relative16(value, in fields);
                byte low = (byte)word;
                byte high = (byte)(word >> InstructionEncoding.BitsPerByte);
                image[offset + (big ? 1 : 0)] = low;
                image[offset + (big ? 0 : 1)] = high;
                return offset + 2;
            case OperandFieldKind.Long:
                int addressSpace = fields.Form.AddressBank == IsaBankSource.Encoded
                    ? InstructionEncoding.AddressSpace(fields.Codes) : 1 << 24;

                int address = Address(value, addressSpace, line);
                image[offset + (big ? 2 : 0)] = (byte)address;
                image[offset + 1] = (byte)(address >> InstructionEncoding.BitsPerByte);
                image[offset + (big ? 0 : 2)] = (byte)(address >> (2 * InstructionEncoding.BitsPerByte));
                return offset + 3;
            case OperandFieldKind.DoubleWord:
                // A negative value emits its two's-complement form, as .dword does.
                if (value is < int.MinValue or > uint.MaxValue)
                {
                    throw new AssemblyError(line, "Operand is outside the 32-bit range.");
                }

                for (int part = 0; part < sizeof(uint); part++)
                {
                    int shift = (big ? sizeof(uint) - 1 - part : part) * InstructionEncoding.BitsPerByte;
                    image[offset + part] = (byte)(value >> shift);
                }

                return offset + sizeof(uint);
            default:
                throw new AssemblyError(line, $"The {field} operand field cannot be assembled.");
        }
    }

    /// <summary>
    ///  Gets whether the native emitter can write a form's field layout and address geometry.
    /// </summary>
    /// <param name="codes">The selected instruction set.</param>
    /// <param name="form">The operand form.</param>
    /// <returns>Whether native syntax can encode the form.</returns>
    internal static bool SupportsNativeForm(InstructionSet codes, OperandForm form) =>
        SupportsNativeForm(codes, form, assembling: IsBanked(codes));

    private static bool SupportsNativeForm(InstructionSet codes, OperandForm form, bool assembling)
    {
        // Flat export retains its conservative field support; banked export verifies the emitted bytes.
        if ((form.IsBankQualified && !(assembling && IsBanked(codes))) || (form.ReverseFields && !assembling))
        {
            return false;
        }

        for (int index = 0; index < form.FieldCount; index++)
        {
            OperandFieldKind field = form.Field(index);
            if (codes.HasOpcodePatterns)
            {
                if (!OperandForm.IsPatternField(field) && field != OperandFieldKind.Word) { return false; }
            }
            else if (field is OperandFieldKind.Relative8 or OperandFieldKind.Relative16)
            {
                bool declaredBank = assembling
                    && IsBanked(codes)
                    && form.AddressBank is IsaBankSource.Program or IsaBankSource.Zero;

                if (!declaredBank && (codes.AddressBits != 16 || codes.PcWrapBits != 16))
                {
                    return false;
                }
            }
            else if (OperandForm.IsPostbyte(field))
            {
                if (!form.HasPostbyte || codes.Postbytes is null) { return false; }
            }
            else if (assembling && field is OperandFieldKind.Long or OperandFieldKind.Signature)
            {
                continue;
            }
            else if (field is not (OperandFieldKind.Byte
                or OperandFieldKind.Word
                or OperandFieldKind.DoubleWord
                or OperandFieldKind.Displacement8
                or OperandFieldKind.BitNumber
                or OperandFieldKind.HighBitNumber
                or OperandFieldKind.SpecialPage
                or OperandFieldKind.Restart
                or OperandFieldKind.RestartNumber))
            {
                return false;
            }
        }

        return true;
    }

    private static void RequireNativeForm(InstructionSet codes, OperandForm form, int line)
    {
        if (form.StateWidth != IsaStateWidth.Fixed)
        {
            throw new AssemblyError(line, "The operand width depends on the M/X CPU mode, which the assembler cannot determine.");
        }

        if (!SupportsNativeForm(codes, form, assembling: true))
        {
            throw new AssemblyError(line, $"Form '{form.Name}' cannot be assembled in instruction set '{codes.Name}'; use .byte to preserve its bytes.");
        }
    }

    // A bit number, restart address or restart number sits in bits 3-5 of the last opcode byte.
    private const int OpcodeFieldShift = 3;

    // The MELPS 740's bit number sits in bits 5-7.
    private const int HighOpcodeFieldShift = 5;
    private const int RestartMask = 0x38;

    /// <summary>
    ///  Classifies operand syntax once, before choosing an address width during layout.
    /// </summary>
    /// <param name="codes">The CPU's instruction set.</param>
    /// <param name="matcher">The instruction set's operand forms.</param>
    /// <param name="statement">The instruction with its resolved mnemonic ID and once-compacted operand.</param>
    /// <remarks>
    ///  <para>
    ///   Classification never throws: an unsupported form is reported by the pass that reaches the statement,
    ///   keeping diagnostics in statement order.
    ///  </para>
    /// </remarks>
    private static void ClassifyOperand(InstructionSet codes, OperandFormMatcher matcher, ref LayoutStatement statement)
    {
        if (codes.HasOpcodePatterns)
        {
            ClassifyPattern(codes, matcher, ref statement);
            return;
        }

        int prefix = AssemblySyntax.AbsolutePrefixLength(statement.EncodingOperand.Span);
        if (prefix != 0)
        {
            statement.ForcesAbsolute = true;
            statement.EncodingOperand = statement.EncodingOperand[prefix..];
        }

        int zeroPrefix = AssemblySyntax.ZeroPagePrefixLength(statement.EncodingOperand.Span);
        if (zeroPrefix != 0)
        {
            statement.ForcesZeroPage = true;
            statement.EncodingOperand = statement.EncodingOperand[zeroPrefix..];
        }

        bool banked = IsBanked(codes);
        if (banked && AssemblySyntax.LongPrefixLength(statement.EncodingOperand.Span) is int longPrefix and > 0)
        {
            statement.ForcesLong = true;
            statement.EncodingOperand = statement.EncodingOperand[longPrefix..];
        }

        ReadOnlySpan<char> span = statement.EncodingOperand.Span;
        if (codes.Description.AngleWidths
            && !statement.ForcesAbsolute
            && !statement.ForcesZeroPage
            && !statement.ForcesLong
            && !span.IsEmpty
            && span[0] is '<' or '>'
            && codes.Postbytes?.HasSyntax(OperandFieldKind.IndexedPostbyte, span) != true)
        {
            if (span[0] == '<')
            {
                statement.ForcesZeroPage = true;
            }
            else
            {
                statement.ForcesAbsolute = true;
            }

            statement.EncodingOperand = statement.EncodingOperand[1..].TrimStart();
        }
        else if (codes.Description.AngleWidths
            && !statement.ForcesAbsolute
            && !statement.ForcesZeroPage
            && matcher.AddressStart(codes, statement.Mnemonic, span) is > 0 and int start
            && span[start..] is ['<' or '>', ..] prefixed
            && codes.Postbytes?.HasSyntax(OperandFieldKind.IndexedPostbyte, prefixed) != true)
        {
            // The width prefix of an address after an immediate, as in the HD6309's OIM #$80,<FLAGS.
            statement.ForcesZeroPage = prefixed[0] == '<';
            statement.ForcesAbsolute = !statement.ForcesZeroPage;
            statement.EncodingOperand = (span[..start].ToString() + prefixed[1..].TrimStart().ToString()).AsMemory();
        }

        statement.Form = matcher.Classify(
            codes,
            statement.Mnemonic,
            statement.EncodingOperand.Span,
            out ushort narrow,
            forceAddress: banked && (statement.ForcesAbsolute || statement.ForcesZeroPage || statement.ForcesLong));

        statement.HasNarrowForm = narrow != OperandFormMatcher.NoForm;
    }

    /// <summary>
    ///  Finds expression ranges in the compact operand using the assembler's form and codec selection.
    /// </summary>
    /// <param name="codes">The selected instruction set.</param>
    /// <param name="mnemonic">The instruction's mnemonic ID.</param>
    /// <param name="compact">The compact operand, including any width prefix.</param>
    /// <param name="forcesAbsolute">Whether the mnemonic has a forced-absolute suffix.</param>
    /// <param name="ranges">Receives the expression ranges in the compact operand.</param>
    /// <param name="prefixLength">Receives the length of any width prefix.</param>
    /// <returns>The number of ranges, or -1 if the operand is not yet a match.</returns>
    internal static int OperandExpressionRanges(
        InstructionSet codes,
        int mnemonic,
        ReadOnlyMemory<char> compact,
        bool forcesAbsolute,
        Span<Range> ranges,
        out int prefixLength)
    {
        OperandFormMatcher matcher = OperandFormMatcher.Get(codes.Description);
        LayoutStatement statement = new()
        {
            Mnemonic = mnemonic,
            EncodingOperand = compact,
            ForcesAbsolute = forcesAbsolute
        };

        ClassifyOperand(codes, matcher, ref statement);
        ReadOnlyMemory<char> operand = statement.EncodingOperand;
        prefixLength = compact.Length - operand.Length;

        // A width prefix after an immediate, as in OIM #$80,<FLAGS, moves only the address.
        int removed = prefixLength;
        if (removed != 0 && compact.Span[0] == '#' && operand.Span[0] == '#') { prefixLength = 0; }
        int formId = statement.Form;
        if (!codes.TryGet(mnemonic, formId, out int encoding))
        {
            if (!statement.HasNarrowForm) { return -1; }
            formId = codes.Forms[formId].Narrow;
            if (!codes.TryGet(mnemonic, formId, out encoding)) { return -1; }
        }

        OperandForm form = codes.Forms[formId];
        if (form.FieldCount == 0) { return 0; }
        if (form.HasPostbyte && codes.Postbytes is { } postbytes)
        {
            int leading = form.AddressField;
            ReadOnlyMemory<char> field = operand;
            if (leading != 0)
            {
                if (matcher.ExpressionRanges(operand.Span, form.Id, ranges) != form.FieldCount) { return -1; }
                field = operand[ranges[leading]];
                ReadOnlyMemory<char> immediate = operand[ranges[0]];
                if (!TryExpressionRange(operand.Span, immediate.Span, prefixLength, out ranges[0])) { return -1; }
            }

            // A postbyte's own < or > stays in its text, so nothing was removed before it.
            bool matched = postbytes.TryParse(form.Field(leading), field, out PostbyteOperand parsed, out _)
                && TryExpressionRange(operand.Span, parsed.Expression.Span, prefixLength, out ranges[leading]);

            return !matched ? -1 : parsed.Expression.IsEmpty ? leading : leading + 1;
        }

        int count = matcher.ExpressionRanges(operand.Span, form.Id, ranges);
        for (int field = 0; field < count; field++)
        {
            ReadOnlyMemory<char> expression = operand[ranges[field]];
            ReadOnlyMemory<char> index = default;
            ReadOnlyMemory<char> qualifier = default;
            if (codes.HasOpcodePatterns && form.Field(field) == OperandFieldKind.Extended)
            {
                if (!Codec(codes).TryParse(
                    codes.ExtendedFieldClass(encoding, field), expression, out ExtensionOperand parsed, out _))
                {
                    return -1;
                }

                expression = parsed.Expression;
                index = parsed.Index;
                qualifier = parsed.Qualifier;
            }

            int moved = field == form.AddressField ? removed : prefixLength;
            if (!TryExpressionRange(operand.Span, expression.Span, moved, out ranges[field])) { return -1; }
            if (!TryExtendRange(operand.Span, index.Span, moved, ref ranges[field])
                || !TryExtendRange(operand.Span, qualifier.Span, moved, ref ranges[field]))
            {
                return -1;
            }
        }

        return count;
    }

    // Only punctuation and registers are between an address and its index or qualifier, so one range has the names of all.
    // The index is first in the 8086's $F000:$E05B.
    private static bool TryExtendRange(
        ReadOnlySpan<char> operand,
        ReadOnlySpan<char> expression,
        int prefix,
        ref Range range)
    {
        if (expression.IsEmpty) { return true; }
        if (!TryExpressionRange(operand, expression, prefix, out Range added)) { return false; }
        range = range.End.Value == 0
            ? added
            : Math.Min(range.Start.Value, added.Start.Value)..Math.Max(range.End.Value, added.End.Value);

        return true;
    }

    private static bool TryExpressionRange(
        ReadOnlySpan<char> operand,
        ReadOnlySpan<char> expression,
        int prefix,
        out Range range)
    {
        range = default;
        if (expression.IsEmpty) { return true; }
        if (!operand.Overlaps(expression, out int start) || start < 0 || expression.Length > operand.Length - start)
        {
            return false;
        }

        start += prefix;
        range = start..(start + expression.Length);
        return true;
    }

    /// <summary>
    ///  Checks the exported syntax and width choice, and the bytes when a symbol may change a codec operand.
    /// </summary>
    /// <param name="codes">The selected instruction set.</param>
    /// <param name="matcher">The set's operand matcher.</param>
    /// <param name="encoding">The decoded encoding's ID.</param>
    /// <param name="operand">The exported operand text.</param>
    /// <param name="symbols">The final addresses of the exported labels and equates.</param>
    /// <param name="firstPassSymbols">The symbols known when the first layout pass reaches this instruction.</param>
    /// <param name="address">The instruction's original address.</param>
    /// <param name="patternBytes">The original bytes for a pattern with a substituted symbol, or empty.</param>
    /// <param name="needsNarrowPrefix">Whether only the first pass selected another width.</param>
    /// <returns>Whether the native syntax preserves the instruction.</returns>
    internal static bool MatchesExportedOperand(
        InstructionSet codes,
        OperandFormMatcher matcher,
        int encoding,
        ReadOnlyMemory<char> operand,
        AssemblySymbols symbols,
        AssemblySymbols firstPassSymbols,
        int address,
        ReadOnlySpan<byte> patternBytes,
        out bool needsNarrowPrefix)
    {
        needsNarrowPrefix = false;
        IsaEncoding decoded = codes.Encodings[encoding];
        int mnemonic = decoded.Mnemonic;
        int form = decoded.Form;
        if (!codes.HasOpcodePatterns && codes.Exclusion(mnemonic) is not null) { return false; }

        LayoutStatement statement = new(0, label: null, LayoutOperation.Instruction, operand) { Mnemonic = mnemonic };
        ClassifyOperand(codes, matcher, ref statement);
        if (statement.Form == OperandFormMatcher.NoForm
            || (statement.ForcesAbsolute && (statement.ForcesZeroPage || !statement.HasNarrowForm)))
        {
            return false;
        }

        if (!statement.HasNarrowForm)
        {
            return statement.Form == form
                && (!statement.ForcesZeroPage || codes.Forms[form].IsNarrow)
                && (patternBytes.IsEmpty || MatchesPatternBytes(ref statement, codes, matcher, encoding, symbols, address, patternBytes));
        }

        int wide = statement.Form;
        int narrow = codes.Forms[wide].Narrow;
        ReadOnlyMemory<char> expression = matcher.Expression(statement.EncodingOperand, wide);
        try
        {
            OperandForm narrowForm = codes.Forms[narrow];
            if (!TryValue(expression, symbols, address, statement.Line, out long value, out bool contextual)
                || SelectAddressForm(codes, mnemonic, wide, narrow, FitsNarrowOperand(narrowForm, value), in statement) != form)
            {
                return false;
            }

            if (!contextual) { return true; }
            bool known = TryValue(expression, firstPassSymbols, address, statement.Line, out long firstValue);
            needsNarrowPrefix = SelectAddressForm(
                codes, mnemonic, wide, narrow, known && FitsNarrowOperand(narrowForm, firstValue), in statement) != form;

            return !needsNarrowPrefix;
        }
        catch (AssemblyError)
        {
            // A layout error makes this spelling ineligible; the exporter keeps the original bytes instead.
            return false;
        }
    }

    /// <summary>
    ///  Lays out an instruction with a postbyte field, which its instruction set's codec parses and sizes.
    /// </summary>
    /// <param name="postbytes">The instruction set's postbyte codec.</param>
    /// <param name="codes">The instruction set.</param>
    /// <param name="encoding">The selected encoding.</param>
    /// <param name="statement">The instruction.</param>
    /// <param name="symbols">Values and variable bindings known so far in this pass.</param>
    /// <param name="address">The location counter.</param>
    /// <param name="allowShrink">Whether the field may get shorter than in the previous pass.</param>
    /// <returns>The instruction's length.</returns>
    private static int LayoutPostbyteLength(
        PostbyteCodec postbytes,
        InstructionSet codes,
        int encoding,
        ref LayoutStatement statement,
        AssemblySymbols symbols,
        int address,
        bool allowShrink)
    {
        IsaEncoding value = codes.Encodings[encoding];
        OperandForm form = codes.Forms[value.Form];
        OperandFieldKind kind = form.Field(form.AddressField);
        int start = value.OpcodeLength + form.FieldOffset(form.AddressField);
        ReadOnlyMemory<char> text = form.AddressField == 0
            ? statement.EncodingOperand
            : OperandFormMatcher.Get(codes.Description).Expression(statement.EncodingOperand, form.Id);

        if (!postbytes.TryParse(kind, text, out PostbyteOperand operand, out string? error))
        {
            throw new AssemblyError(statement.Line, error);
        }

        bool known = false;
        long result = 0;
        if (!operand.Expression.IsEmpty)
        {
            known = TryLayoutValue(ref statement, operand.Expression, symbols, address, out result);
        }

        // A field written before its operand's value settles keeps its first length, as other forms do.
        int previous = statement.Size - start;
        if (statement.SourceOrder && previous > 0)
        {
            return statement.Size;
        }

        int size = postbytes.LayoutSize(in operand, known, result, (address + start) & ushort.MaxValue);
        return start + (!allowShrink && previous > size ? previous : size);
    }

    /// <summary>
    ///  Encodes a postbyte field at the length layout chose.
    /// </summary>
    /// <param name="codes">The instruction set.</param>
    /// <param name="destination">The field's bytes.</param>
    /// <param name="kind">The field kind.</param>
    /// <param name="statement">The instruction.</param>
    /// <param name="operand">The operand text.</param>
    /// <param name="symbols">The final symbol values.</param>
    private static void EmitPostbyteField(
        InstructionSet codes,
        Span<byte> destination,
        OperandFieldKind kind,
        in LayoutStatement statement,
        ReadOnlyMemory<char> operand,
        AssemblySymbols symbols)
    {
        PostbyteCodec postbytes = codes.Postbytes
            ?? throw new AssemblyError(statement.Line, $"Instruction set '{codes.Name}' has no postbyte codec.");

        if (!postbytes.TryParse(kind, operand, out PostbyteOperand parsed, out string? error))
        {
            throw new AssemblyError(statement.Line, error);
        }

        long value = parsed.Expression.IsEmpty ? 0 : EmittedLayoutValue(in statement, parsed.Expression, symbols);
        int fieldAddress = (statement.Address + statement.Size - destination.Length) & ushort.MaxValue;
        if (!postbytes.TryEncode(in parsed, value, fieldAddress, destination, out error))
        {
            throw new AssemblyError(statement.Line, error);
        }
    }

    /// <summary>
    ///  Selects the classified form, choosing an address width from the current layout's symbol values.
    /// </summary>
    /// <param name="codes">The CPU's instruction set.</param>
    /// <param name="matcher">The instruction set's operand forms.</param>
    /// <param name="statement">The instruction with its classified operand syntax.</param>
    /// <param name="symbols">Values known so far in this layout pass.</param>
    /// <param name="project">Original instruction syntax for diagnostics.</param>
    /// <param name="address">The instruction address used for the location counter.</param>
    /// <param name="allowShrink">Whether an absolute encoding from the previous pass may become zero-page.</param>
    /// <returns>The encoding's ID, retained through final emission.</returns>
    /// <remarks>
    ///  <para>
    ///   Shrinking an instruction moves later labels, which can push an operand back out of zero page. Once
    ///   shrinking stops, the previous wide choice is kept, so such an operand settles as a valid absolute form.
    ///  </para>
    /// </remarks>
    private static int SelectEncoding(
        InstructionSet codes,
        OperandFormMatcher matcher,
        ref LayoutStatement statement,
        AssemblySymbols symbols,
        AssemblyProject project,
        int address,
        bool allowShrink)
    {
        int mnemonic = statement.Mnemonic;
        int line = statement.Line;
        int form = IsBanked(codes)
            ? SelectBankedForm(codes, matcher, ref statement, symbols, address, allowShrink)
            : SelectFlatForm(codes, matcher, ref statement, symbols, address, allowShrink);

        if (!codes.TryGet(mnemonic, form, out int encoding))
        {
            string operation = project.Statements[line].Operation.ToUpperInvariant();
            throw new AssemblyError(
                line,
                $"Unknown instruction or unsupported addressing mode: {operation} {statement.EncodingOperand}.");
        }

        return codes.Exclusion(mnemonic) is { } reason
            ? throw new AssemblyError(
                line,
                string.Format(CultureInfo.InvariantCulture, reason, project.Statements[line].Operation))
            : encoding;
    }

    private static int SelectFlatForm(
        InstructionSet codes,
        OperandFormMatcher matcher,
        ref LayoutStatement statement,
        AssemblySymbols symbols,
        int address,
        bool allowShrink)
    {
        int form = statement.Form;
        int mnemonic = statement.Mnemonic;
        int line = statement.Line;
        bool narrowForm = statement.HasNarrowForm || (form != OperandFormMatcher.NoForm && codes.Forms[form].IsNarrow);
        if (statement.ForcesZeroPage && (statement.ForcesAbsolute || !narrowForm))
        {
            throw new AssemblyError(line, "Forced zero-page addressing requires a zero-page address form.");
        }

        if (statement.ForcesAbsolute && !statement.HasNarrowForm)
        {
            throw new AssemblyError(line, "Forced absolute addressing requires an address operand.");
        }

        if (statement.HasNarrowForm)
        {
            int narrow = codes.Forms[form].Narrow;

            // Evaluate even when only one width exists, so expression errors surface in the same pass and statement.
            ReadOnlyMemory<char> expression = matcher.Expression(statement.EncodingOperand, form);
            // Unknown forward values use a wide encoding unless the CPU offers only the narrow form.
            bool known = TryLayoutValue(ref statement, expression, symbols, address, out long value);
            if (statement.SourceOrder && statement.Encoding is { } fixedEncoding)
            {
                return codes.Encodings[fixedEncoding].Form;
            }

            bool keepWide = !allowShrink && statement.Encoding is { } previous && codes.Encodings[previous].Form == form;
            bool small = known && !keepWide && FitsNarrowOperand(codes.Forms[narrow], value);
            form = SelectAddressForm(codes, mnemonic, form, narrow, small, in statement);
        }

        return form;
    }

    private static bool FitsNarrowOperand(OperandForm narrow, long value) =>
        FitsNarrowOperand(OperandForm.FieldSize(narrow.Field(narrow.AddressField)), value);

    private static bool FitsNarrowOperand(int byteCount, long value) =>
        value >= 0 && value <= (1L << (byteCount * InstructionEncoding.BitsPerByte)) - 1;

    private static int SelectAddressForm(
        InstructionSet codes,
        int mnemonic,
        int wide,
        int narrow,
        bool small,
        in LayoutStatement statement)
    {
        // A forced width never falls back to the narrow form, even when the CPU lacks the wide one.
        bool shrink = !statement.ForcesAbsolute && (small || !codes.Has(mnemonic, wide));
        return statement.ForcesZeroPage || (shrink && codes.Has(mnemonic, narrow)) ? narrow : wide;
    }

    /// <summary>
    ///  Computes the signed displacement in the current PC window, after checking any PBR qualification.
    /// </summary>
    /// <param name="target">The resolved absolute target address.</param>
    /// <param name="fields">The address after the instruction, address geometry and diagnostic position.</param>
    /// <returns>The signed displacement in the PC window.</returns>
    private static long RelativeDisplacement(long target, in FieldContext fields)
    {
        if (!IsBanked(fields.Codes)) { Word(target, fields.Line); }
        else if (target < 0 || (ulong)target > fields.Codes.AddressMask)
        {
            throw new AssemblyError(fields.Line, "Relative target is outside the CPU address range.");
        }

        uint mask = PcMask(fields.Codes);
        long displacement = (target - fields.Next) & mask;
        return displacement > mask / 2 ? displacement - ((long)mask + 1) : displacement;
    }

    /// <summary>
    ///  Encodes a signed 16-bit branch displacement with program-counter wrapping.
    /// </summary>
    /// <param name="target">The resolved absolute target address.</param>
    /// <param name="fields">The address after the instruction, address geometry and diagnostic position.</param>
    /// <returns>The displacement as an unsigned word.</returns>
    private static int Relative16(long target, in FieldContext fields)
    {
        long displacement = RelativeDisplacement(target, in fields);
        return displacement is >= short.MinValue and <= short.MaxValue
            ? unchecked((ushort)displacement)
            : throw new AssemblyError(fields.Line, "Branch target is outside the signed 16-bit range.");
    }

    /// <summary>
    ///  Requires a byte-sized value instead of silently truncating an expression.
    /// </summary>
    /// <param name="value">The resolved value.</param>
    /// <param name="line">The input-model statement index for diagnostics.</param>
    /// <returns>The validated byte.</returns>
    private static byte Byte(long value, int line) => value is >= 0 and <= byte.MaxValue
        ? (byte)value : throw new AssemblyError(line, "Operand is outside the byte range; use < or > for extraction.");

    /// <summary>
    ///  Requires a value in the CPU's unsigned 16-bit address space.
    /// </summary>
    /// <param name="value">The resolved value.</param>
    /// <param name="line">The input-model statement index for diagnostics.</param>
    /// <returns>The validated word value.</returns>
    private static int Word(long value, int line) => value is >= 0 and <= ushort.MaxValue
        ? (int)value : throw new AssemblyError(line, "Operand is outside the 16-bit address range.");

    /// <summary>
    ///  Checks that a value is an address within the assembly's address space.
    /// </summary>
    /// <param name="value">The resolved value.</param>
    /// <param name="addressSpace">The number of bytes the assembly's widest CPU addresses.</param>
    /// <param name="line">The input-model statement index for diagnostics.</param>
    /// <returns>The validated address.</returns>
    private static int Address(long value, int addressSpace, int line) => value >= 0 && value < addressSpace
        ? (int)value : throw new AssemblyError(line, $"Operand is outside the {AddressSpaceText(addressSpace)} address range.");

    /// <summary>
    ///  Names an address space by its width, as diagnostics do.
    /// </summary>
    /// <param name="addressSpace">The number of addressable bytes.</param>
    /// <returns>The width, such as <c>16-bit</c> or <c>24-bit</c>.</returns>
    private static string AddressSpaceText(int addressSpace)
    {
        // The generator's .NET Standard 2.0 lacks BitOperations.
        int bits = 0;
        while (bits < 31 && 1 << bits < addressSpace) { bits++; }
        return addressSpace == InstructionEncoding.MaximumAddressSpaceSize ? "32-bit" : $"{bits}-bit";
    }

    /// <summary>
    ///  Evaluates operands that layout otherwise defers to emission, surfacing early variable reads.
    /// </summary>
    /// <param name="statement">A data or assertion statement.</param>
    /// <param name="symbols">Values and variable bindings known so far in this pass.</param>
    /// <param name="address">The location counter.</param>
    private static void CheckVariableReads(in LayoutStatement statement, AssemblySymbols symbols, int address)
    {
        if (statement.Kind == LayoutOperation.Assertion)
        {
            TryValue(AssertionOperand(statement.EncodingOperand, statement.Line, out _), symbols, address, statement.Line, out _);
            return;
        }

        foreach (ReadOnlyMemory<char> expression in new AssemblyOperands(statement.EncodingOperand, statement.Line))
        {
            if (!AssemblySyntax.IsStringLiteral(expression.Span))
            {
                TryValue(expression, symbols, address, statement.Line, out _);
            }
        }
    }

    private static ReadOnlyMemory<char> AssertionOperand(ReadOnlyMemory<char> text, int line, out string? message)
    {
        message = null;
        if (text.Span.IndexOf(',') < 0) { return text; }
        AssemblyOperands operands = new(text, line);
        operands.MoveNext();
        ReadOnlyMemory<char> expression = operands.Current;
        if (!operands.MoveNext() || !AssemblySyntax.IsStringLiteral(operands.Current.Span))
        {
            throw new AssemblyError(line, "An assertion message must be a quoted string.");
        }

        message = operands.Current.Span[1..^1].ToString();
        return operands.MoveNext() ? throw new AssemblyError(line, "An assertion takes an expression and optional message.") : expression;
    }

    private static bool DefersEvaluation(LayoutOperation kind) => kind switch
    {
        LayoutOperation.Byte => true,
        LayoutOperation.HighAscii => true,
        LayoutOperation.Word => true,
        LayoutOperation.Ca65Address => true,
        LayoutOperation.Dword => true,
        LayoutOperation.BigEndianWord => true,
        LayoutOperation.FarAddress => true,
        LayoutOperation.Assertion => true,
        _ => false
    };

    /// <summary>
    ///  Evaluates an expression that must resolve at this phase, reporting unresolved symbols as errors.
    /// </summary>
    /// <param name="text">The expression slice.</param>
    /// <param name="symbols">The currently available symbol values.</param>
    /// <param name="address">The value of the location counter.</param>
    /// <param name="line">The input-model statement index for diagnostics.</param>
    /// <returns>The resolved integer value.</returns>
    private static long Value(ReadOnlyMemory<char> text, AssemblySymbols symbols, int address, int line) =>
        Value(text, symbols, address, line, out _);

    private static long Value(
        ReadOnlyMemory<char> text,
        AssemblySymbols symbols,
        int address,
        int line,
        out ExpressionAddressKind kind)
    {
        return TryValue(text, symbols, address, line, out long value, out _, out kind)
            ? value
            : throw new AssemblyError(line, $"Unresolved expression '{text}'.");
    }

    /// <summary>
    ///  Evaluates without rejecting forward references and translates checked overflow to an addressed error.
    /// </summary>
    /// <param name="text">The expression slice.</param>
    /// <param name="symbols">The currently available symbol values.</param>
    /// <param name="address">The value of the location counter.</param>
    /// <param name="line">The input-model statement index for diagnostics.</param>
    /// <param name="value">The result, meaningful only when all referenced symbols resolved.</param>
    /// <returns>Whether the value is known in this pass.</returns>
    private static bool TryValue(ReadOnlyMemory<char> text, AssemblySymbols symbols, int address, int line, out long value) =>
        TryValue(text, symbols, address, line, out value, out _);

    /// <summary>
    ///  Evaluates without rejecting forward references, also reporting whether the value depends on layout.
    /// </summary>
    /// <param name="text">The expression slice.</param>
    /// <param name="symbols">The currently available symbol values.</param>
    /// <param name="address">The value of the location counter.</param>
    /// <param name="line">The input-model statement index for diagnostics.</param>
    /// <param name="value">The result, meaningful only when all referenced symbols resolved.</param>
    /// <param name="contextual">Whether the expression read a symbol or the location counter.</param>
    /// <returns>Whether the value is known in this pass.</returns>
    private static bool TryValue(
        ReadOnlyMemory<char> text,
        AssemblySymbols symbols,
        int address,
        int line,
        out long value,
        out bool contextual)
    {
        return TryValue(text, symbols, address, line, out value, out contextual, out _);
    }

    private static bool TryValue(
        ReadOnlyMemory<char> text,
        AssemblySymbols symbols,
        int address,
        int line,
        out long value,
        out bool contextual,
        out ExpressionAddressKind kind,
        ExpressionPrograms? recording = null)
    {
        try
        {
            ExpressionEvaluator evaluator = new(text, symbols, address, line, recording);
            bool known = evaluator.TryEvaluate(out value, out kind);
            contextual = evaluator.IsContextual;
            return known;
        }
        catch (OverflowException)
        {
            throw new AssemblyError(line, "Expression overflow.");
        }
    }

    /// <summary>
    ///  Evaluates a statement's layout expression, reusing a value that its text alone determined in an earlier pass.
    /// </summary>
    /// <param name="statement">The statement owning the expression and its cached value.</param>
    /// <param name="text">The statement's single layout-time expression.</param>
    /// <param name="symbols">The currently available symbol values.</param>
    /// <param name="address">The value of the location counter.</param>
    /// <param name="value">The result, meaningful only when all referenced symbols resolved.</param>
    /// <returns>Whether the value is known in this pass.</returns>
    /// <remarks>
    ///  <para>
    ///   The first evaluation always interprets the text, so every diagnostic still surfaces in the first pass at
    ///   the same statement. A literal's value cannot change, so later passes reuse it. Any other expression is
    ///   recorded while it is interpreted, and later passes and emission replay that program instead.
    ///  </para>
    /// </remarks>
    private static bool TryLayoutValue(
        ref LayoutStatement statement,
        ReadOnlyMemory<char> text,
        AssemblySymbols symbols,
        int address,
        out long value)
    {
        return TryLayoutValue(ref statement, text, symbols, address, out value, out _);
    }

    private static bool TryLayoutValue(
        ref LayoutStatement statement,
        ReadOnlyMemory<char> text,
        AssemblySymbols symbols,
        int address,
        out long value,
        out ExpressionAddressKind kind)
    {
        if (statement.LiteralValue is { } literal)
        {
            value = literal;
            kind = statement.LiteralIsQualified ? ExpressionAddressKind.Qualified : ExpressionAddressKind.Scalar;
            return true;
        }

        if (statement.ProgramLength != 0)
        {
            return TryRecordedValue(in statement, symbols, address, out value, out kind);
        }

        ExpressionPrograms programs = symbols.Programs;
        int start = programs.Count;
        bool known = TryValue(text, symbols, address, statement.Line, out value, out bool contextual, out kind, programs);
        if (contextual)
        {
            statement.ProgramStart = start;
            statement.ProgramLength = programs.Count - start;
        }
        else
        {
            programs.Truncate(start);
            statement.LiteralValue = value;
            statement.LiteralIsQualified = kind == ExpressionAddressKind.Qualified;
        }

        return known;
    }

    /// <summary>
    ///  Replays a recorded expression, translating checked overflow to an addressed error as interpretation does.
    /// </summary>
    /// <param name="statement">The statement whose layout expression was recorded.</param>
    /// <param name="symbols">The currently available symbol values and recorded programs.</param>
    /// <param name="address">The value of the location counter.</param>
    /// <param name="value">The result, meaningful only when all referenced symbols resolved.</param>
    /// <param name="kind">The result's address provenance.</param>
    /// <returns>Whether the value is known in this pass.</returns>
    private static bool TryRecordedValue(
        in LayoutStatement statement,
        AssemblySymbols symbols,
        int address,
        out long value,
        out ExpressionAddressKind kind)
    {
        try
        {
            return symbols.Programs.TryEvaluate(
                statement.ProgramStart,
                statement.ProgramLength,
                symbols,
                address,
                statement.Line,
                out value,
                out kind);
        }
        catch (OverflowException)
        {
            throw new AssemblyError(statement.Line, "Expression overflow.");
        }
    }

    /// <summary>
    ///  Evaluates a stabilized statement's layout expression during emission, reusing its literal or recording.
    /// </summary>
    /// <param name="statement">The statement whose layout expression is being emitted.</param>
    /// <param name="text">The same expression text that layout evaluated.</param>
    /// <param name="symbols">The final symbol values.</param>
    /// <returns>The resolved integer value.</returns>
    private static long EmittedLayoutValue(in LayoutStatement statement, ReadOnlyMemory<char> text, AssemblySymbols symbols)
    {
        return EmittedLayoutValue(in statement, text, symbols, out _);
    }

    private static long EmittedLayoutValue(
        in LayoutStatement statement,
        ReadOnlyMemory<char> text,
        AssemblySymbols symbols,
        out ExpressionAddressKind kind)
    {
        if (statement.ProgramLength != 0)
        {
            return TryRecordedValue(in statement, symbols, statement.Address, out long value, out kind)
                ? value
                : throw new AssemblyError(statement.Line, $"Unresolved expression '{text}'.");
        }

        if (statement.LiteralValue is { } literal)
        {
            kind = statement.LiteralIsQualified ? ExpressionAddressKind.Qualified : ExpressionAddressKind.Scalar;
            return literal;
        }

        return Value(text, symbols, statement.Address, statement.Line, out kind);
    }

    /// <summary>
    ///  Evaluates a statement's layout expression that must resolve in this pass.
    /// </summary>
    /// <param name="statement">The statement owning the expression and its cached value.</param>
    /// <param name="text">The statement's single layout-time expression.</param>
    /// <param name="symbols">The currently available symbol values.</param>
    /// <param name="address">The value of the location counter.</param>
    /// <returns>The resolved integer value.</returns>
    private static long LayoutValue(
        ref LayoutStatement statement,
        ReadOnlyMemory<char> text,
        AssemblySymbols symbols,
        int address)
    {
        return TryLayoutValue(ref statement, text, symbols, address, out long value)
            ? value
            : throw new AssemblyError(statement.Line, $"Unresolved expression '{text}'.");
    }

    /// <summary>
    ///  Determines directive size while validating the complete operand list without materializing its slices.
    /// </summary>
    /// <param name="text">The directive operands.</param>
    /// <param name="line">The input-model statement index for diagnostics.</param>
    /// <param name="allowStrings">Whether a string literal may supply one element per character.</param>
    /// <returns>The number of data elements.</returns>
    private static int DataLength(ReadOnlyMemory<char> text, int line, bool allowStrings)
    {
        int count = 0;
        foreach (ReadOnlyMemory<char> operand in new AssemblyOperands(text, line))
        {
            if (!AssemblySyntax.IsStringLiteral(operand.Span))
            {
                count++;
            }
            else if (allowStrings)
            {
                count += operand.Length - 2;
            }
            else
            {
                throw new AssemblyError(line, "String literals are only valid in .byte and .hiascii.");
            }
        }

        return count;
    }

    /// <summary>
    ///  Evaluates a .section statement's name, origin and size.
    /// </summary>
    /// <param name="statement">The .section statement.</param>
    /// <param name="symbols">Values known so far in this layout pass.</param>
    /// <param name="address">The location counter before the section starts.</param>
    /// <param name="addressSpace">The number of bytes the assembly's widest CPU addresses.</param>
    /// <param name="maximumBankSize">The largest program bank available to the source, or zero for linear CPUs.</param>
    /// <returns>The validated section.</returns>
    private static LayoutSection SectionOperands(
        in LayoutStatement statement,
        AssemblySymbols symbols,
        int address,
        int addressSpace,
        int maximumBankSize)
    {
        int line = statement.Line;
        AssemblyOperands operands = new(statement.EncodingOperand, line);
        ReadOnlyMemory<char> name = operands.MoveNext() ? operands.Current : default;
        ReadOnlyMemory<char> origin = operands.MoveNext() ? operands.Current : default;
        ReadOnlyMemory<char> size = operands.MoveNext() ? operands.Current : default;
        ReadOnlyMemory<char> fill = operands.MoveNext() ? operands.Current : default;
        ReadOnlyMemory<char> trim = operands.MoveNext() ? operands.Current : default;
        if (size.IsEmpty || operands.MoveNext() || !AssemblySyntax.IsPlainIdentifier(name.Span))
        {
            throw new AssemblyError(line, ".section requires a name, origin and size.");
        }

        long start = Value(origin, symbols, address, line);
        long length = Value(size, symbols, address, line);
        return start < 0 || start >= addressSpace || length <= 0 || length > Math.Max(maximumBankSize, addressSpace - start)
            ? throw new AssemblyError(line, $".section must fit within the {AddressSpaceText(addressSpace)} address space.")
            : new(name.ToString(), (int)start, (int)length, line)
            {
                FillByte = fill.IsEmpty ? (byte)0 : Byte(Value(fill, symbols, address, line), line),
                Trim = !trim.IsEmpty && Value(trim, symbols, address, line) != 0
            };
    }

    /// <summary>
    ///  Decides whether a dialect's first CPU directive also selects the CPU for preceding statements.
    /// </summary>
    /// <param name="dialect">The syntax of the CPU directive.</param>
    /// <returns>False for source-order CPU selections in ca65 and Merlin.</returns>
    internal static bool SelectsInitialInstructionSet(AssemblyDialect dialect) =>
        dialect is not (AssemblyDialect.Ca65 or AssemblyDialect.Merlin);

    /// <summary>
    ///  Maps a .cpu operand to its instruction set, such as <c>Mos6502</c> or the subset <c>65SC02</c>.
    /// </summary>
    /// <param name="name">The .cpu operand.</param>
    /// <param name="sets">Instruction sets keyed by name.</param>
    /// <param name="codes">The selected instruction set.</param>
    /// <returns>Whether the name selects a known CPU.</returns>
    internal static bool TryCpu(
        string name,
        IReadOnlyDictionary<string, InstructionSet> sets,
        [NotNullWhen(returnValue: true)] out InstructionSet? codes) => sets.TryGetValue(name, out codes);

    /// <summary>
    ///  Validates .res arity and separates its size expression from its optional emission-time fill expression.
    /// </summary>
    /// <param name="text">The count and optional fill operands.</param>
    /// <param name="line">The input-model statement index for diagnostics.</param>
    /// <param name="fill">The fill expression, or empty memory when the default zero fill applies.</param>
    /// <returns>The required count expression.</returns>
    private static ReadOnlyMemory<char> ReserveOperands(ReadOnlyMemory<char> text, int line, out ReadOnlyMemory<char> fill)
    {
        AssemblyOperands operands = new(text, line);
        operands.MoveNext();
        ReadOnlyMemory<char> count = operands.Current;
        fill = operands.MoveNext() ? operands.Current : default;
        return operands.MoveNext() ? throw new AssemblyError(line, ".res accepts count and optional fill byte.") : count;
    }
}
