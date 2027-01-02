// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;

namespace Retrocore.Isa;

/// <summary>
///  Reads an instruction set description file.
/// </summary>
/// <remarks>
///  <para>
///   The file has an <c>[isa]</c> section (byte order, registers, flags and the words documentation names
///   them by, mnemonic rules and subsets), a
///   <c>[forms]</c> section (operand forms in matching order), and one section per instruction set holding
///   <c>opcode Mnemonic Form</c> lines. <c>[Name : Base]</c> starts from <c>Base</c>'s encodings and replaces
///   the opcodes it lists, and inherits its entry points. <c>#</c> starts a comment outside quotes.
///  </para>
///  <para>
///   An opcode is one to four hex bytes, or a bit pattern (below). A <c>*</c> among the bytes marks where the
///   operand bytes go when the rest of the opcode follows them, as in the Z80's <c>DD CB * 46</c>. With
///   <c>literal-forms</c> set, an opcode line may name an undeclared form, which becomes a literal form whose
///   pattern is its name.
///  </para>
///  <para>
///   A set whose opcodes are 16-bit words with operand fields in their bits gives each as a bit pattern instead,
///   such as <c>0111_DDD_0_iiiiiiii MOVEQ Quick $1=i $2=D</c>; one whose opcodes are bytes does the same with eight
///   bits. A set with both reads the 16 bits as the opcode byte and the one after it, and 24 bits, of which the first
///   16 are fixed, as an opcode of three bytes. One of 32 bits has a second word that selects the instruction or holds
///   operands, in a set whose others have 16. <c>0</c> and <c>1</c> are fixed bits, letters are field bits, and
///   <c>$n=letters</c> binds the form's field <c>n</c> to them, with <c>:class</c> after an <c>ext</c> field's letters
///   for the set's <see cref="ExtensionWordCodec"/>. A word two patterns match decodes as the one that fixes more bits.
///  </para>
///  <para>
///   <c>address-bits in Set n</c> overrides the family width for a set and its derivatives;
///   <c>pc-wrap-bits n</c> limits PC-relative operations to the low bits of that address. A set that uses a
///   postbyte or extension-word codec keeps the family width, must match any required codec width, and cannot
///   wrap the PC at a narrower width. The structural limits also apply when parsing without a codec instance.
///   Fields <c>m</c> and <c>x</c> require mode state for sizing; they must be the form's only field and
///   cannot be used with split or bit-pattern opcodes, overlap other opcodes, or share a split opcode's prefix.
///   Fields <c>long</c> and <c>signature</c> decode
///   as three and one bytes respectively. <c>reverse-fields</c> reverses the wire order of two byte fields.
///   <c>narrow-of=</c> relates two fixed-width forms.
///   In stack effects, <c>m</c> and <c>x</c> select register widths and <c>e</c> selects the interrupt-frame length.
///   A form's <c>pointer-bank=</c> describes the pointer fetch separately from the final <c>bank=</c>; it and
///   <c>bank=pointer</c> need the form's <c>pointer</c> role.
///   A plain relative control-flow operand uses the program bank by default, or bank zero if so declared.
///   A byte, word or long operand can supply a direct target's offset within a declared program or zero bank.
///   An encoded direct target's field must carry the full address width to establish its bank.
///   If its declared bank cannot be determined from the operand and the PC, it has no direct target.
///   A postbyte must be the only operand field or follow one <c>byte</c> field, follow a contiguous byte opcode, and
///   use at most 16 address bits.
///   Encodings that select postbyte or extension-word fields cannot qualify their bank.
///   Restart fields and multi-field forms with a relative operand cannot qualify their bank.
///   A leading PC-relative target cannot also depend on an index or base register.
///   Bank qualifiers and address roles cannot conflict, and signature and mode-dependent fields do not name addresses.
///   <c>flow repeat</c> marks an instruction that can repeat before falling through. A fixed <c>target</c> requires
///   an operand-free, opcode-implied destination, not an indexed, indirect, or bank-qualified form. It must fit
///   each set selecting it, after any mnemonic-and-form override.
///   Effect <c>parts</c> and the flags register cannot be split. An explicit alias used as a part must belong only
///   to its backing register and must not overlap another explicit part. When a partition has an explicit part,
///   the explicit and legacy part widths together must account for the whole register.
///  </para>
/// </remarks>
public static partial class IsaParser
{
    /// <summary>
    ///  Parses a description.
    /// </summary>
    /// <param name="text">The file's text.</param>
    /// <param name="postbytes">
    ///  Supplies each instruction set's <see cref="PostbyteCodec"/> by set name, for a description whose forms
    ///  have postbyte fields; without one, those forms do not decode.
    /// </param>
    /// <param name="extensions">
    ///  Supplies each instruction set's <see cref="ExtensionWordCodec"/> by set name, for a description whose
    ///  bit patterns have ext fields; without one, the patterns with ext fields do not decode.
    /// </param>
    /// <returns>The description, with its instruction sets.</returns>
    /// <exception cref="FormatException">The text is malformed; the message names the line.</exception>
    public static IsaDescription Parse(
        string text,
        Func<string, PostbyteCodec?>? postbytes = null,
        Func<string, ExtensionWordCodec?>? extensions = null)
    {
        Endianness endianness = Endianness.Little;
        int addressBits = 16;
        List<IsaRegister> registers = [];
        List<IsaFlag> flags = [];
        List<OperandForm> forms = [];
        IsaRules rules = new();
        List<(string Name, string Base, HashSet<string> Excluded, string Message)> subsets = [];
        Dictionary<string, (string? Base, SortedDictionary<ulong, IsaEntry> Entries)> sets = [with(StringComparer.Ordinal)];

        List<string> order = [];
        HashSet<string> formNames = [with(StringComparer.Ordinal)];
        HashSet<(string Section, ulong Key)> listed = [];
        string section = "";
        string[] lines = text.Replace("\r\n", "\n").Split('\n');
        for (int index = 0; index < lines.Length; index++)
        {
            int number = index + 1;
            List<string> tokens = Tokens(lines[index]);
            if (tokens.Count == 0) { continue; }
            // A header is the whole line in brackets; a form named like [IX+d] still has its quoted pattern.
            if (tokens[0].StartsWith('[') && tokens[^1].EndsWith(']'))
            {
                string header = string.Join(" ", tokens).Trim('[', ']');
                string[] parts = header.Split(':');
                section = parts[0].Trim();
                if (section is not ("isa" or "forms"))
                {
                    string? baseName = parts.Length > 1 ? parts[1].Trim() : null;
                    if (sets.ContainsKey(section) || (baseName is not null && !sets.ContainsKey(baseName)))
                    {
                        throw Error(number, $"Unknown, malformed, or duplicate section '{header}'.");
                    }

                    SortedDictionary<ulong, IsaEntry> entries = baseName is null
                        ? []
                        : new(sets[baseName].Entries);

                    sets[section] = (baseName, entries);
                    order.Add(section);
                }

                continue;
            }

            switch (section)
            {
                case "isa":
                    Setting(tokens, number, ref endianness, ref addressBits, registers, flags, rules, subsets);
                    break;
                case "forms":
                    if (!formNames.Add(tokens[0])) { throw Error(number, $"Duplicate form '{tokens[0]}'."); }
                    forms.Add(Form(tokens, number, checked((ushort)forms.Count), forms));
                    break;
                case "":
                    throw Error(number, "Expected a section.");
                default:
                    if (IsPattern(tokens[0]))
                    {
                        if (tokens.Count < 3) { throw Error(number, "Expected 'pattern Mnemonic Form'."); }
                        LiteralForm(tokens[2], number, rules, formNames, forms);
                        PatternLine(tokens, number, section, sets[section].Entries, listed, forms);
                        break;
                    }

                    (uint opcode, byte length, byte splitAt, int next) = Opcode(tokens, number);
                    (bool undocumented, byte cycles, byte taken) = Options(tokens, next + 2, number);
                    string formName = tokens[next + 1];
                    LiteralForm(formName, number, rules, formNames, forms);
                    if (forms.Find(form => form.Name == formName) is { } declared && HasPatternField(declared))
                    {
                        throw Error(number, $"Form '{formName}' holds fields in opcode bits; give the opcode as a bit pattern.");
                    }

                    // The length is part of the key, so a prefix byte and a longer opcode starting with it differ.
                    // A derived section replaces its base's opcodes, but lists each of its own only once.
                    ulong key = ((ulong)length << 32) | opcode;
                    if (!listed.Add((section, key))) { throw Error(number, "The section lists this opcode twice."); }
                    sets[section].Entries[key] = new(opcode, length, tokens[next], formName, undocumented, splitAt)
                    {
                        Cycles = cycles,
                        CyclesTaken = taken
                    };

                    break;
            }
        }

        if (rules.EffectRegisters is { InUse: false } effectRegisters)
        {
            effectRegisters.AddAliases(registers, rules.RegisterAliases);
        }

        // Global addresses are checked per set, after applying each set's address-bits override.
        IsaDescription description = new()
        {
            Endianness = endianness,
            AddressBits = addressBits,
            PcWrapBits = rules.PcWrap?.Bits,
            RegisterAliases = rules.RegisterAliases,
            EmulationRegister = rules.EmulationRegister,
            NativeVectors = rules.NativeVectors,
            EmulationVectors = rules.EmulationVectors,
            Registers = registers,
            Flags = flags,
            EffectRegisters = rules.EffectRegisters?.Names ?? [],
            EffectMasks = rules.EffectRegisters?.Masks,
            Forms = forms,
            Vectors = rules.Vectors,
            EntryPoints = rules.EntryPoints,
            AngleWidths = rules.AngleWidths
        };

        // A subset named like a set would replace it; [isa] comes before the sets, so this is checked once both are known.
        foreach ((string name, _, _, _) in subsets)
        {
            if (sets.ContainsKey(name)) { throw Error(0, $"Subset '{name}' repeats the name of an instruction set."); }
        }

        foreach (string name in rules.SetEntryPoints.Keys)
        {
            if (!sets.ContainsKey(name) && !subsets.Exists(subset => string.Equals(subset.Name, name, StringComparison.OrdinalIgnoreCase)))
            {
                throw Error(0, $"Entry points name an unknown instruction set '{name}'.");
            }
        }

        foreach (string name in rules.SetAddressBits.Keys)
        {
            if (!sets.ContainsKey(name) && !subsets.Exists(subset => string.Equals(subset.Name, name, StringComparison.OrdinalIgnoreCase)))
            {
                throw Error(0, $"Address width names an unknown instruction set '{name}'.");
            }
        }

        Dictionary<string, InstructionSet> result = [with(StringComparer.OrdinalIgnoreCase)];
        foreach (string name in order)
        {
            result[name] = InstructionSet.Create(
                name,
                description,
                sets[name].Entries,
                rules,
                excluded: null,
                message: null,
                postbytes?.Invoke(name),
                extensions?.Invoke(name),
                EntryPointsOf(name, sets[name].Base),
                ScopesOf(name, sets[name].Base));
        }

        foreach ((string name, string baseName, HashSet<string> excluded, string message) in subsets)
        {
            if (!sets.TryGetValue(baseName, out var source))
            {
                throw Error(0, $"Subset '{name}' names an unknown base '{baseName}'.");
            }

            result[name] = InstructionSet.Create(
                name,
                description,
                source.Entries,
                rules,
                excluded,
                message,
                postbytes?.Invoke(name),
                extensions?.Invoke(name),
                EntryPointsOf(name, baseName),
                ScopesOf(name, baseName));
        }

        if (result.Count == 0) { rules.ValidateAddresses(addressBits, set: null, scopes: []); }
        description.InstructionSets = result;
        CheckEffects(rules, result);
        return description;

        // The set, the sets it is built on, then the description: where its effects lines are looked for.
        List<string> ScopesOf(string name, string? baseName)
        {
            List<string> scopes = [name];
            for (string? current = baseName; current is not null; current = sets.TryGetValue(current, out var set) ? set.Base : null)
            {
                scopes.Add(current);
            }

            scopes.Add("");
            return scopes;
        }

        // The description's entry points, then the set's own and those of the sets it is built on.
        List<uint> EntryPointsOf(string name, string? baseName)
        {
            List<uint> points = [.. rules.EntryPoints];
            for (string? current = name; current is not null; )
            {
                if (rules.SetEntryPoints.TryGetValue(current, out var own))
                {
                    foreach ((uint point, _) in own)
                    {
                        if (!points.Contains(point)) { points.Add(point); }
                    }
                }

                current = current == name ? baseName : sets.TryGetValue(current, out var set) ? set.Base : null;
            }

            return points;
        }
    }

    // With literal-forms set, an undeclared form becomes a literal form whose pattern is its name.
    private static void LiteralForm(string formName, int number, IsaRules rules, HashSet<string> formNames, List<OperandForm> forms)
    {
        if (!rules.LiteralForms || formNames.Contains(formName)) { return; }
        if (formName.Contains("{}"))
        {
            throw Error(number, $"Form '{formName}' has an expression; declare it in [forms].");
        }

        formNames.Add(formName);
        forms.Add(new((ushort)forms.Count, formName, [formName], []));
    }

    private static void Setting(
        List<string> tokens,
        int number,
        ref Endianness endianness,
        ref int addressBits,
        List<IsaRegister> registers,
        List<IsaFlag> flags,
        IsaRules rules,
        List<(string, string, HashSet<string>, string)> subsets)
    {
        switch (tokens[0])
        {
            case "endian":
                if (tokens.Count != 2 || tokens[1] is not ("big" or "little"))
                {
                    throw Error(number, "Expected 'endian little' or 'endian big'.");
                }

                endianness = tokens[1] == "big" ? Endianness.Big : Endianness.Little;
                break;
            case "address-bits":
                if (tokens.Count == 4 && tokens[1] == "in")
                {
                    if (!rules.SetAddressBits.TryAdd(tokens[2], AddressWidth(tokens[3], number)))
                    {
                        throw Error(number, $"Address width already specified for '{tokens[2]}'.");
                    }
                }
                else
                {
                    addressBits = tokens.Count == 2
                        && int.TryParse(tokens[1], NumberStyles.None, CultureInfo.InvariantCulture, out int bits)
                        && bits is >= 8 and <= 32
                            ? bits
                            : throw Error(number, "Expected 'address-bits n', with n from 8 to 32.");
                }

                break;
            case "pc-wrap-bits":
                if (tokens.Count != 2 || rules.PcWrap.HasValue)
                {
                    throw Error(number, "Expected one 'pc-wrap-bits n' line.");
                }

                rules.PcWrap = (AddressWidth(tokens[1], number), number);
                break;
            case "register-alias":
                RegisterAlias(tokens, number, registers, rules);
                break;
            case "emulation-register":
                if (tokens.Count != 2
                    || rules.EmulationRegister is not null
                    || !registers.Exists(register => register.Name == tokens[1] && register.Bits == 1))
                {
                    throw Error(number, "Expected 'emulation-register Register' naming a declared 1-bit register.");
                }

                rules.EmulationRegister = tokens[1];
                break;
            case "emulation-flag":
                int emulationFlag = tokens.Count == 3 ? flags.FindIndex(value => value.Name == tokens[1]) : -1;
                if (emulationFlag < 0 || flags[emulationFlag].EmulationRole is not null)
                {
                    throw Error(number, "Expected 'emulation-flag Flag role' for a declared flag.");
                }

                flags[emulationFlag] = flags[emulationFlag] with { EmulationRole = tokens[2] };
                break;
            case "registers":
                for (int index = 1; index < tokens.Count; index++)
                {
                    string[] parts = tokens[index].Split(':');
                    if (parts.Length != 2 || !int.TryParse(parts[1], NumberStyles.None, CultureInfo.InvariantCulture, out int width))
                    {
                        throw Error(number, $"Expected 'Name:bits', not '{tokens[index]}'.");
                    }

                    registers.Add(new(parts[0], width));
                }

                break;
            case "flags":
                if (tokens.Count < 3) { throw Error(number, "Expected 'flags Register Name=bit ...'."); }
                for (int index = 2; index < tokens.Count; index++)
                {
                    string[] parts = tokens[index].Split('=');
                    if (parts.Length != 2 || !int.TryParse(parts[1], NumberStyles.None, CultureInfo.InvariantCulture, out int bit))
                    {
                        throw Error(number, $"Expected 'Name=bit', not '{tokens[index]}'.");
                    }

                    flags.Add(new(parts[0], tokens[1], bit));
                }

                break;
            case "flag":
                // flag Name word|word "what it means": the words documentation names the flag by.
                int flag = tokens.Count == 4 && tokens[3].StartsWith('"')
                    ? flags.FindIndex(known => known.Name == tokens[1])
                    : throw Error(number, "Expected 'flag Name word \"description\"'.");

                if (flag < 0) { throw Error(number, $"'{tokens[1]}' is not a flag the flags line lists."); }
                flags[flag] = flags[flag] with
                {
                    Words = tokens[2].Split('|'),
                    Description = Unquote(tokens[3])
                };

                break;
            case "bit-suffix":
                for (int index = 1; index < tokens.Count; index++) { rules.BitSuffix.Add(tokens[index]); }
                break;
            case "prefer":
                for (int index = 1; index < tokens.Count; index++)
                {
                    rules.Preferred.Add(uint.Parse(tokens[index], NumberStyles.HexNumber, CultureInfo.InvariantCulture));
                }

                break;
            case "subset":
                // subset Name of Base exclude A B C message "text with {0} for the operation"
                int of = tokens.IndexOf("of");
                int exclude = tokens.IndexOf("exclude");
                int message = tokens.IndexOf("message");
                if (of != 2 || exclude != 4 || message < exclude || message + 2 != tokens.Count)
                {
                    throw Error(number, "Expected 'subset Name of Base exclude ... message \"text\"'.");
                }

                HashSet<string> excluded = new(tokens.GetRange(5, message - 5), StringComparer.OrdinalIgnoreCase);
                if (string.Equals(tokens[1], tokens[3], StringComparison.OrdinalIgnoreCase)
                    || subsets.Exists(subset => string.Equals(subset.Item1, tokens[1], StringComparison.OrdinalIgnoreCase)))
                {
                    throw Error(number, $"Subset '{tokens[1]}' repeats the name of its base or of another subset.");
                }

                subsets.Add((tokens[1], tokens[3], excluded, Unquote(tokens[message + 1])));
                break;
            case "flow":
                InstructionFlow flow = tokens.Count < 2 ? InstructionFlow.Next : tokens[1] switch
                {
                    "branch" => InstructionFlow.ConditionalBranch,
                    "jump" => InstructionFlow.Jump,
                    "indirect-jump" => InstructionFlow.IndirectJump,
                    "call" => InstructionFlow.Call,
                    "return" => InstructionFlow.Return,
                    "break" => InstructionFlow.Break,
                    "wait" => InstructionFlow.Wait,
                    "stop" => InstructionFlow.Stop,
                    "repeat" => InstructionFlow.Repeat,
                    _ => throw Error(number, $"Unknown flow class '{tokens[1]}'.")
                };

                if (flow == InstructionFlow.Next) { throw Error(number, "Expected 'flow class Instruction ...'."); }
                for (int index = 2; index < tokens.Count; index++) { rules.Flows[tokens[index]] = flow; }
                break;
            case "access":
                // Reads need no entry, but 'read' overrides an instruction's access for a form, as ASL:Accumulator.
                if (tokens.Count < 3) { throw Error(number, "Expected 'access kind Instruction ...'."); }
                MemoryAccess access = tokens[1] switch
                {
                    "read" => MemoryAccess.Read,
                    "write" => MemoryAccess.Write,
                    "read-write" => MemoryAccess.ReadWrite,
                    "address" => MemoryAccess.Address,
                    _ => throw Error(number, $"Unknown access '{tokens[1]}'.")
                };

                for (int index = 2; index < tokens.Count; index++) { rules.Access[tokens[index]] = access; }
                break;
            case "parts":
                Parts(tokens, number, registers, flags, rules);
                break;
            case "stack":
                Stack(tokens, number, registers, flags, rules);
                break;
            case "effects":
                Effects(tokens, number, registers, flags, rules);
                break;
            case "literal-forms":
                rules.LiteralForms = tokens.Count == 1 ? true : throw Error(number, "Expected 'literal-forms'.");
                break;
            case "vectors":
                Addresses(tokens, number, rules.Vectors, rules.AddressLines);
                break;
            case "native-vectors":
            case "emulation-vectors":
                ModeVectors(tokens, number, rules);
                break;
            case "entry-points":
                // entry-points a b ...: every set's; entry-points in Name a b ...: one set's, and those built on it.
                if (tokens.Count > 1 && tokens[1] == "in")
                {
                    if (tokens.Count < 4) { throw Error(number, "Expected 'entry-points in Name address ...'."); }
                    if (!rules.SetEntryPoints.TryGetValue(tokens[2], out var own))
                    {
                        own = [];
                        rules.SetEntryPoints[tokens[2]] = own;
                    }

                    for (int index = 3; index < tokens.Count; index++)
                    {
                        own.Add((Address(tokens[index], number), number));
                    }

                    break;
                }

                Addresses(tokens, number, rules.EntryPoints, rules.AddressLines);
                break;
            case "conditional":
                // conditional Mnemonic[:Form] ...: calls (and returns) that run only when a condition holds.
                if (tokens.Count < 2) { throw Error(number, "Expected 'conditional Instruction ...'."); }
                for (int index = 1; index < tokens.Count; index++) { rules.Conditional.Add(tokens[index]); }
                break;
            case "target":
                // target Mnemonic[:Form] address: a fixed target the opcode implies, such as the 8085's RSTV to $40.
                if (tokens.Count != 3
                    || !uint.TryParse(tokens[2], NumberStyles.HexNumber, CultureInfo.InvariantCulture, out uint target))
                {
                    throw Error(number, "Expected 'target Mnemonic hex-address'.");
                }

                rules.Targets[tokens[1]] = (target, number);
                break;
            case "indirect-page-wrap":
                for (int index = 1; index < tokens.Count; index++) { rules.IndirectPageWrap.Add(tokens[index]); }
                break;
            case "angle-widths":
                rules.AngleWidths = tokens.Count == 1 ? true : throw Error(number, "Expected 'angle-widths'.");
                break;
            case "alias":
                if (tokens.Count < 2) { throw Error(number, "Expected 'alias Alias=Mnemonic ...'."); }
                for (int index = 1; index < tokens.Count; index++)
                {
                    string[] parts = tokens[index].Split('=');
                    if (parts.Length != 2 || parts[0].Length == 0 || parts[1].Length == 0)
                    {
                        throw Error(number, $"Expected 'Alias=Mnemonic', not '{tokens[index]}'.");
                    }

                    rules.Aliases[parts[0]] = parts[1];
                }

                break;
            default:
                throw Error(number, $"Unknown setting '{tokens[0]}'.");
        }
    }

    private static void Addresses(List<string> tokens, int number, List<uint> addresses, List<(uint, int)> lines)
    {
        for (int index = 1; index < tokens.Count; index++)
        {
            uint address = Address(tokens[index], number);
            addresses.Add(address);
            lines.Add((address, number));
        }
    }

    private static uint Address(string token, int number) =>
        uint.TryParse(token, NumberStyles.HexNumber, CultureInfo.InvariantCulture, out uint address)
            ? address
            : throw Error(number, $"Expected a hex address, not '{token}'.");

    private static int AddressWidth(string token, int number) =>
        int.TryParse(token, NumberStyles.None, CultureInfo.InvariantCulture, out int bits) && bits is >= 8 and <= 32
            ? bits
            : throw Error(number, $"Expected a width from 8 to 32 bits, not '{token}'.");

    private static void RegisterAlias(List<string> tokens, int number, List<IsaRegister> registers, IsaRules rules)
    {
        IsaRegister? register = tokens.Count == 5 ? registers.Find(value => value.Name == tokens[2]) : null;
        if (register is null
            || rules.EffectRegisters is { InUse: true }
            || !int.TryParse(tokens[3], NumberStyles.None, CultureInfo.InvariantCulture, out int offset)
            || !int.TryParse(tokens[4], NumberStyles.None, CultureInfo.InvariantCulture, out int bits)
            || bits < 1
            || offset > register.Bits - bits
            || rules.RegisterAliases.Exists(alias => string.Equals(alias.Name, tokens[1], StringComparison.OrdinalIgnoreCase))
            || registers.Exists(value => string.Equals(value.Name, tokens[1], StringComparison.OrdinalIgnoreCase)))
        {
            throw Error(number, "Expected 'register-alias Alias Register offset bits' for a unique view inside a declared register, before any effects line.");
        }

        rules.RegisterAliases.Add(new(tokens[1], register.Name, offset, bits, number));
    }

    private static void ModeVectors(List<string> tokens, int number, IsaRules rules)
    {
        if (tokens.Count < 2) { throw Error(number, "Expected at least one 'Name=hex-address' vector."); }
        Dictionary<string, uint> vectors = tokens[0] == "native-vectors" ? rules.NativeVectors : rules.EmulationVectors;
        for (int index = 1; index < tokens.Count; index++)
        {
            string[] parts = tokens[index].Split('=');
            if (parts.Length != 2
                || parts[0].Length == 0
                || !uint.TryParse(parts[1], NumberStyles.HexNumber, CultureInfo.InvariantCulture, out uint address)
                || !vectors.TryAdd(parts[0], address))
            {
                throw Error(number, $"Expected a unique 'Name=hex-address' vector, not '{tokens[index]}'.");
            }

            rules.AddressLines.Add((address, number));
        }
    }

    private static IsaBankSource BankSource(string token, int number) => token switch
    {
        "zero" => IsaBankSource.Zero,
        "dbr" => IsaBankSource.Data,
        "pbr" => IsaBankSource.Program,
        "encoded" => IsaBankSource.Encoded,
        "pointer" => IsaBankSource.Pointer,
        _ => throw Error(number, $"Unknown bank source '{token}'.")
    };

    private static OperandForm Form(List<string> tokens, int number, ushort id, List<OperandForm> forms)
    {
        List<string> patterns = [];
        List<OperandFieldKind> fields = [];
        bool exclusive = false;
        bool narrow = false;
        bool indexed = false;
        bool registerRelative = false;
        bool reverseFields = false;
        IsaBankSource addressBank = IsaBankSource.None, pointerBank = IsaBankSource.None;
        OperandRole role = OperandRole.None;
        int narrowOf = -1;
        string? message = null;
        List<int> order = [];
        for (int index = 1; index < tokens.Count; index++)
        {
            string token = tokens[index];
            if (token.StartsWith('"'))
            {
                patterns.Add(Unquote(token));
            }
            else if (token == "exclusive")
            {
                exclusive = true;
            }
            else if (token == "narrow")
            {
                narrow = true;
            }
            else if (token == "indexed")
            {
                indexed = true;
            }
            else if (token == "register-relative")
            {
                registerRelative = true;
            }
            else if (token is "memory" or "pointer")
            {
                OperandRole declared = token == "memory" ? OperandRole.Memory : OperandRole.Pointer;
                if (role != OperandRole.None && role != declared)
                {
                    throw Error(number, "Conflicting 'memory' and 'pointer' roles.");
                }

                role = declared;
            }
            else if (token == "reverse-fields")
            {
                reverseFields = true;
            }
            else if (token.StartsWith("bank=", StringComparison.Ordinal))
            {
                IsaBankSource bank = BankSource(token[5..], number);
                if (addressBank != IsaBankSource.None && bank != addressBank)
                {
                    throw Error(number, "Conflicting 'bank=' qualifiers.");
                }

                addressBank = bank;
            }
            else if (token.StartsWith("pointer-bank=", StringComparison.Ordinal))
            {
                IsaBankSource bank = BankSource(token[13..], number);
                if (pointerBank != IsaBankSource.None && bank != pointerBank)
                {
                    throw Error(number, "Conflicting 'pointer-bank=' qualifiers.");
                }

                pointerBank = bank;
            }
            else if (token.StartsWith("fields=", StringComparison.Ordinal))
            {
                foreach (string field in token[7..].Split(','))
                {
                    fields.Add(field switch
                    {
                        "byte" => OperandFieldKind.Byte,
                        "word" => OperandFieldKind.Word,
                        "long" => OperandFieldKind.Long,
                        "m" => OperandFieldKind.ImmediateM,
                        "x" => OperandFieldKind.ImmediateX,
                        "signature" => OperandFieldKind.Signature,
                        "rel8" => OperandFieldKind.Relative8,
                        "rel16" => OperandFieldKind.Relative16,
                        "disp8" => OperandFieldKind.Displacement8,
                        "bit" => OperandFieldKind.BitNumber,
                        "high-bit" => OperandFieldKind.HighBitNumber,
                        "special-page" => OperandFieldKind.SpecialPage,
                        "rst" => OperandFieldKind.Restart,
                        "rstn" => OperandFieldKind.RestartNumber,
                        "indexed" => OperandFieldKind.IndexedPostbyte,
                        "pair" => OperandFieldKind.RegisterPair,
                        "sysmask" => OperandFieldKind.SystemStackMask,
                        "usermask" => OperandFieldKind.UserStackMask,
                        "bits" => OperandFieldKind.OpcodeBits,
                        "sbits" => OperandFieldKind.SignedOpcodeBits,
                        "quick" => OperandFieldKind.QuickOpcodeBits,
                        "ext" => OperandFieldKind.Extended,
                        "dword" => OperandFieldKind.DoubleWord,
                        "operands" => OperandFieldKind.RegisterOperands,
                        "block-up" => OperandFieldKind.BlockUp,
                        "block-down" => OperandFieldKind.BlockDown,
                        "block-out" => OperandFieldKind.BlockOut,
                        "block-in" => OperandFieldKind.BlockIn,
                        "bit-load" => OperandFieldKind.BitLoad,
                        "bit-store" => OperandFieldKind.BitStore,
                        _ => throw Error(number, $"Unknown field kind '{field}'.")
                    });
                }
            }
            else if (token.StartsWith("narrow-of=", StringComparison.Ordinal))
            {
                string wide = token[10..];
                narrowOf = forms.FindIndex(form => form.Name == wide);
                if (narrowOf < 0) { throw Error(number, $"'{wide}' must be a form declared earlier."); }
            }
            else if (token.StartsWith("extension-order=", StringComparison.Ordinal))
            {
                foreach (string field in token[16..].Split(','))
                {
                    order.Add(int.TryParse(field, NumberStyles.None, CultureInfo.InvariantCulture, out int position)
                        ? position - 1
                        : throw Error(number, "Expected 'extension-order=n,n,...'."));
                }
            }
            else if (token.StartsWith("message=", StringComparison.Ordinal))
            {
                message = Unquote(token[8..]);
            }
            else
            {
                throw Error(number, $"Unknown form option '{token}'.");
            }
        }

        if (patterns.Count == 0) { throw Error(number, $"Form '{tokens[0]}' needs a quoted pattern."); }
        if (fields.Count > 1 && fields.Exists(field => field is OperandFieldKind.ImmediateM or OperandFieldKind.ImmediateX))
        {
            throw Error(number, "A state-dependent field must be the only operand field.");
        }

        if (reverseFields && (fields.Count != 2 || fields.Exists(field => field != OperandFieldKind.Byte)))
        {
            throw Error(number, "'reverse-fields' requires two byte fields.");
        }

        if (role != OperandRole.Pointer && (pointerBank != IsaBankSource.None || addressBank == IsaBankSource.Pointer))
        {
            throw Error(number, "'pointer-bank=' and 'bank=pointer' need the 'pointer' role.");
        }

        foreach (string pattern in patterns)
        {
            int holes = OperandForm.HoleCount(pattern);
            if (pattern.Length != 0 && holes != fields.Count && !(holes == 1 && fields.Count > 1))
            {
                throw Error(number, $"Pattern \"{pattern}\" needs one hole per field, or one hole for a field list.");
            }
        }

        int opcodeFields = 0;
        foreach (OperandFieldKind field in fields)
        {
            if (OperandForm.IsOpcodeField(field)) { opcodeFields++; }
        }

        // Three bits of an opcode byte hold one field; a bit pattern's letters hold as many as it binds.
        if (opcodeFields > 1) { throw Error(number, $"Form '{tokens[0]}' can hold only one field in the opcode."); }

        // An extension order names every field once and moves only extension words, so no field has operand bytes:
        // each is held in opcode bits or is an ext field.
        if (order.Count != 0)
        {
            bool[] seen = new bool[fields.Count];
            bool valid = order.Count == fields.Count && fields.TrueForAll(OperandForm.IsPatternField);
            foreach (int field in order)
            {
                valid &= field >= 0 && field < seen.Length && !seen[field];
                if (valid) { seen[field] = true; }
            }

            if (!valid)
            {
                throw Error(number, "An extension order names each field once, and only opcode-bit and ext fields.");
            }
        }

        OperandForm result = new(id, tokens[0], patterns, fields)
        {
            Exclusive = exclusive,
            NarrowOf = narrowOf,
            IsNarrow = narrow || narrowOf >= 0,
            Role = role,
            IsIndexed = indexed,
            IsRegisterRelative = registerRelative,
            ReverseFields = reverseFields,
            AddressBank = addressBank,
            PointerBank = pointerBank,
            FieldMessage = message,
            ExtensionOrder = order
        };

        if (registerRelative && fields.Count != result.AddressField + 1)
        {
            throw Error(number, "A register-relative form needs one offset field, after an immediate one if there is any.");
        }

        if (result.IsBankQualified
            && (fields.Exists(static field => field is OperandFieldKind.Restart or OperandFieldKind.RestartNumber)
                || (fields.Count > 1 && result.RelativeField >= 0)))
        {
            throw Error(number, "A bank qualifier cannot be used with a restart field or a relative field in a multi-field form.");
        }

        if (result.RelativeField == 0 && (indexed || registerRelative))
        {
            throw Error(number, "A leading relative field cannot depend on an index or base register.");
        }

        if ((role != OperandRole.None || result.IsBankQualified || indexed || registerRelative)
            && fields.Exists(static field => field is OperandFieldKind.Signature or OperandFieldKind.ImmediateM or OperandFieldKind.ImmediateX))
        {
            throw Error(number, "A signature or mode-dependent immediate field does not describe an address.");
        }

        if (narrowOf >= 0)
        {
            OperandForm wide = forms[narrowOf];
            if (result.StateWidth != IsaStateWidth.Fixed || wide.StateWidth != IsaStateWidth.Fixed)
            {
                throw Error(number, "'narrow-of' needs two fixed-width forms.");
            }

            wide.Narrow = id;
        }

        return result;
    }

    // After the mnemonic and form: 'undocumented', and 't=n' or 't=taken/not' for the nominal clock cycles.
    private static (bool Undocumented, byte Cycles, byte Taken) Options(List<string> tokens, int start, int number)
    {
        const string Expected = "Expected 'opcode Mnemonic Form', optionally followed by 'undocumented' and 't=cycles'.";
        if (tokens.Count < start) { throw Error(number, Expected); }
        bool undocumented = false;
        byte cycles = 0;
        byte taken = 0;
        for (int index = start; index < tokens.Count; index++)
        {
            string token = tokens[index];
            if (token == "undocumented" && !undocumented)
            {
                undocumented = true;
                continue;
            }

            if (cycles != 0 || !token.StartsWith("t=", StringComparison.Ordinal)) { throw Error(number, Expected); }
            string[] parts = token[2..].Split('/');
            if (parts.Length > 2
                || !byte.TryParse(parts[0], NumberStyles.None, CultureInfo.InvariantCulture, out cycles)
                || cycles == 0)
            {
                throw Error(number, Expected);
            }

            // A conditional instruction lists its cycles when taken first; an unconditional one takes them always.
            taken = cycles;
            if (parts.Length == 2 && !byte.TryParse(parts[1], NumberStyles.None, CultureInfo.InvariantCulture, out cycles))
            {
                throw Error(number, Expected);
            }
        }

        return (undocumented, cycles, taken);
    }

    // Leading two-digit hex tokens are the opcode bytes; one '*' among them marks where the operand bytes go. A
    // mnemonic and a form always follow them, before any options, so a mnemonic that reads as hex, such as the
    // 8080's CC, is not taken for an opcode byte.
    private static (uint Opcode, byte Length, byte SplitAt, int Next) Opcode(List<string> tokens, int number)
    {
        int options = tokens.Count;
        while (options > 0 && (tokens[options - 1] == "undocumented" || tokens[options - 1].StartsWith("t=", StringComparison.Ordinal)))
        {
            options--;
        }

        int limit = options - 2;
        uint opcode = 0;
        int length = 0;
        int splitAt = 0;
        int index = 0;
        for (; index < limit; index++)
        {
            if (tokens[index] == "*" && splitAt == 0 && length > 0)
            {
                splitAt = length;
                continue;
            }

            if (length == 4 || !IsHexByte(tokens[index], out uint value)) { break; }
            opcode |= value << (length * 8);
            length++;
        }

        return length == 0
            ? throw Error(number, "Expected opcode bytes.")
            : splitAt == length
                ? throw Error(number, "'*' must come between opcode bytes.")
                : (opcode, (byte)length, (byte)splitAt, index);
    }

    private static bool IsHexByte(string token, out uint value)
    {
        value = 0;
        return token.Length == 2 && uint.TryParse(token, NumberStyles.HexNumber, CultureInfo.InvariantCulture, out value);
    }

    // Splits a line into tokens; quoted strings stay whole, and # outside quotes starts a comment.
    private static List<string> Tokens(string line)
    {
        List<string> tokens = [];
        int index = 0;
        while (index < line.Length)
        {
            char character = line[index];
            if (char.IsWhiteSpace(character))
            {
                index++;
                continue;
            }

            if (character == '#') { break; }
            int start = index;
            bool quoted = false;
            while (index < line.Length && (quoted || !char.IsWhiteSpace(line[index])))
            {
                if (line[index] == '"') { quoted = !quoted; }
                index++;
            }

            tokens.Add(line[start..index]);
        }

        return tokens;
    }

    private static string Unquote(string token) =>
        token.Length >= 2 && token[0] == '"' && token[^1] == '"' ? token[1..^1] : token;

    private static FormatException Error(int line, string message) =>
        new(line > 0 ? $"Line {line}: {message}" : message);
}
