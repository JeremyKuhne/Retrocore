// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;

namespace Retrocore.Isa;

public static partial class IsaParser
{
    private const string ExpectedEffects =
        "Expected 'effects [in Set] Instruction ... [reads ...] [writes ...] [may-write ...] [push|pull|may-push|may-pull [Register] n] [copies ...] [taken Condition]', or '... none'.";

    // The register map effects lines share; the registers and flags lines must come before it.
    private static EffectRegisterMap Map(int number, List<IsaRegister> registers, List<IsaFlag> flags, IsaRules rules)
    {
        if (rules.EffectRegisters is { } existing) { return existing; }
        if (registers.Count > 32) { throw Error(number, "Effects describe at most 32 registers."); }
        rules.EffectRegisters = EffectRegisterMap.Create(registers, flags)
            ?? throw Error(number, "Effects need the flags line before them, naming one 8-bit register of the registers line.");

        return rules.EffectRegisters;
    }

    // parts Whole=Part,Part ...: what a register pair is made of, so writing HL writes H and L.
    private static void Parts(List<string> tokens, int number, List<IsaRegister> registers, List<IsaFlag> flags, IsaRules rules)
    {
        EffectRegisterMap map = Map(number, registers, flags, rules);
        if (tokens.Count < 2 || map.InUse)
        {
            throw Error(number, "Expected 'parts Register=Part,Part ...' before any effects line.");
        }

        for (int index = 1; index < tokens.Count; index++)
        {
            string[] halves = tokens[index].Split('=');
            string[] parts = halves.Length == 2 ? halves[1].Split(',') : [];
            if (parts.Length < 2 || Array.IndexOf(parts, "") >= 0)
            {
                throw Error(number, $"Expected 'Register=Part,Part', not '{tokens[index]}'.");
            }

            if (map.AddParts(halves[0], parts) is { } problem) { throw Error(number, problem); }
        }
    }

    // stack Register: the stack push and pull move through unless they name another.
    private static void Stack(List<string> tokens, int number, List<IsaRegister> registers, List<IsaFlag> flags, IsaRules rules)
    {
        EffectRegisterMap map = Map(number, registers, flags, rules);
        int bit = tokens.Count == 2 ? map.Names.IndexOf(tokens[1]) : -1;
        if (bit < 0 || map.Mask(tokens[1]) != 1u << bit || map.Stack >= 0)
        {
            throw Error(number, "Expected one 'stack Register', naming a register without parts.");
        }

        map.Stack = bit;
    }

    // effects [in Set] Instruction|Instruction:Form|:Form ... then reads, writes and may-write lists of registers,
    // flags by word and operand slots $n; push, pull, may-push and may-pull with an optional register and a count;
    // or none.
    private static void Effects(List<string> tokens, int number, List<IsaRegister> registers, List<IsaFlag> flags, IsaRules rules)
    {
        EffectRegisterMap map = Map(number, registers, flags, rules);
        if (!map.InUse) { map.AddAliases(registers, rules.RegisterAliases); }
        map.InUse = true;
        int index = 1;
        string scope = "";
        if (tokens.Count > 2 && tokens[1] == "in")
        {
            scope = tokens[2];
            index = 3;
        }

        int first = index;
        while (index < tokens.Count && !IsEffectKeyword(tokens[index])) { index++; }
        if (index == first || index == tokens.Count) { throw Error(number, ExpectedEffects); }
        int keys = index;

        uint registersRead = 0, registersWritten = 0, registersMay = 0, registersHidden = 0, operandBits = 0;
        byte flagsRead = 0, flagsWritten = 0, flagsMay = 0, set = 0, cleared = 0, fromOperand = 0, hidden = 0;
        byte pushed = 0, pulled = 0, mayPush = 0, mayPull = 0, readSlots = 0, writeSlots = 0, maySlots = 0;
        IsaStateWidth pushWidth = IsaStateWidth.Fixed, pullWidth = IsaStateWidth.Fixed;
        byte pushSlot = 0, pullSlot = 0;
        List<(int Destination, int Source)> copies = [];
        byte conditionFlags = 0;
        ushort conditionTable = 0;
        int stack = -1;
        HashSet<string> seen = [];
        while (index < tokens.Count)
        {
            string keyword = tokens[index++];
            if (!seen.Add(keyword) || (keyword == "none" && (seen.Count > 1 || index != tokens.Count)))
            {
                throw Error(number, ExpectedEffects);
            }

            if (keyword is "push" or "pull" or "may-push" or "may-pull")
            {
                // An optional register names another stack than the description's, as the 6809's U.
                int own = map.Stack;
                bool hasFollowingCount = index + 1 < tokens.Count && !IsEffectKeyword(tokens[index + 1]);
                if (index < tokens.Count
                    && (hasFollowingCount || StackWidth(tokens[index]) == IsaStateWidth.Fixed)
                    && map.EffectMask(tokens[index], number) != 0)
                {
                    own = map.SingleBit(tokens[index], number);
                    if (own < 0)
                    {
                        throw Error(number, $"'{tokens[index]}' is not a stack register.");
                    }

                    index++;
                }

                // A count, or an operand slot whose register list gives it, as the MC6809's PSHS.
                byte count = 0;
                IsaStateWidth width = index < tokens.Count ? StackWidth(tokens[index]) : IsaStateWidth.Fixed;
                if (width != IsaStateWidth.Fixed && keyword is "push" or "pull")
                {
                    if (keyword == "push") { pushWidth = width; } else { pullWidth = width; }
                }
                else if (index < tokens.Count && keyword is "push" or "pull" && Slot(tokens[index]) is var countSlot && countSlot != 0)
                {
                    if (countSlot != 1)
                    {
                        throw Error(number, "A postbyte stack count must use its register-list slot '$1'.");
                    }

                    if (keyword == "push")
                    {
                        pushSlot = countSlot;
                        pushWidth = IsaStateWidth.Postbyte;
                    }
                    else
                    {
                        pullSlot = countSlot;
                        pullWidth = IsaStateWidth.Postbyte;
                    }
                }
                else
                {
                    count = index < tokens.Count
                        && byte.TryParse(tokens[index], NumberStyles.None, CultureInfo.InvariantCulture, out byte parsed)
                        && parsed != 0
                            ? parsed
                            : throw Error(number, $"Expected '{keyword} [Register] n', or 'push|pull [Register] $1|m|x|e'.");
                }

                index++;
                if (own < 0)
                {
                    throw Error(number, $"'{keyword}' needs a 'stack' line, or a register of its own.");
                }

                if (stack >= 0 && own != stack)
                {
                    throw Error(number, "An instruction's pushes and pulls use one stack.");
                }

                stack = own;
                switch (keyword)
                {
                    case "push": pushed = count; break;
                    case "pull": pulled = count; break;
                    case "may-push": mayPush = count; break;
                    default: mayPull = count; break;
                }

                continue;
            }

            if (keyword == "taken")
            {
                // taken Condition: flag=0, flag=1, flag=flag or flag!=flag, joined by & and then by |.
                string condition = index < tokens.Count ? tokens[index++] : "";
                (conditionFlags, conditionTable) = Condition(condition, flags)
                    ?? throw Error(number, $"Expected 'taken' and a condition on at most four flags, as zero=1 or carry=0&zero=0 or negative!=overflow, not '{condition}'.");

                continue;
            }

            if (keyword == "copies")
            {
                // copies Destination=Source ...: a register, or $n for an operand, set to another's value.
                for (; index < tokens.Count && !IsEffectKeyword(tokens[index]); index++)
                {
                    string[] sides = tokens[index].Split('=');
                    int destination = sides.Length == 2 ? CopySide(sides[0], map, number) : int.MinValue;
                    int source = sides.Length == 2 ? CopySide(sides[1], map, number) : int.MinValue;
                    if (destination == int.MinValue || source == int.MinValue)
                    {
                        throw Error(number, $"Expected 'copies Register=Register', a register without parts or $n each, not '{tokens[index]}'.");
                    }

                    copies.Add((destination, source));
                }

                if (copies.Count is 0 or > 4) { throw Error(number, "Expected one to four copies."); }
                continue;
            }

            bool reads = keyword == "reads";
            bool may = keyword == "may-write";
            for (; index < tokens.Count && !IsEffectKeyword(tokens[index]); index++)
            {
                string token = tokens[index];
                if (Slot(token) is var slotNumber && slotNumber != 0)
                {
                    byte slot = (byte)(1 << (slotNumber - 1));
                    if (reads) { readSlots |= slot; } else if (may) { maySlots |= slot; } else { writeSlots |= slot; }
                    continue;
                }

                int equals = token.IndexOf('=');
                string name = equals < 0 ? token : token[..equals];
                uint mask = map.EffectMask(name, number);
                if (mask != 0 && !reads && !may && token[(equals + 1)..] == "?")
                {
                    // A register written from state the effects leave out.
                    registersWritten |= mask;
                    registersHidden |= mask;
                    flagsWritten |= map.FlagsOf(mask);
                    hidden |= map.FlagsOf(mask);
                    continue;
                }

                if (mask != 0 && equals < 0)
                {
                    byte all = map.FlagsOf(mask);
                    if (reads)
                    {
                        registersRead |= mask;
                        flagsRead |= all;
                    }
                    else if (may)
                    {
                        registersMay |= mask;
                        flagsMay |= all;
                    }
                    else
                    {
                        registersWritten |= mask;
                        flagsWritten |= all;
                    }

                    continue;
                }

                // Flags go by the words documentation names them by; one without words, by its name.
                int found = flags.FindIndex(flag => HasWord(flag, name) || (flag.Words.Count == 0 && flag.Name == name));
                if (found < 0)
                {
                    throw Error(number, $"'{name}' is not a register, or a flag by its word, in effects.");
                }

                byte bit = (byte)(1 << flags[found].Bit);
                if (!reads && !may)
                {
                    flagsWritten |= bit;
                }
                else if (equals >= 0)
                {
                    throw Error(number, $"Only written flags take a value, not '{token}'.");
                }
                else if (reads)
                {
                    flagsRead |= bit;
                }
                else
                {
                    flagsMay |= bit;
                }

                string value = equals < 0 ? "" : token[(equals + 1)..];
                if (value == "0") { cleared |= bit; }
                else if (value == "1") { set |= bit; }
                else if (value == "?") { hidden |= bit; }
                else if (value.Length == 4 && value.StartsWith("bit", StringComparison.Ordinal) && value[3] is >= '0' and <= '7')
                {
                    fromOperand |= bit;
                    operandBits |= (uint)(value[3] - '0' + 1) << (flags[found].Bit * 4);
                }
                else if (equals >= 0)
                {
                    throw Error(number, $"Expected flag=0, flag=1, flag=bitN or flag=?, not '{token}'.");
                }
            }
        }

        if ((conditionFlags & ~flagsRead) != 0)
        {
            throw Error(number, "A condition's flags are read; list them in reads.");
        }

        // What is written on every path is not also written on some.
        registersMay &= ~registersWritten;
        flagsMay = (byte)(flagsMay & ~flagsWritten);
        maySlots = (byte)(maySlots & ~writeSlots);
        if (stack >= 0)
        {
            uint bit = 1u << stack;
            bool always = (pushed | pulled | pushSlot | pullSlot) != 0
                || pushWidth != IsaStateWidth.Fixed
                || pullWidth != IsaStateWidth.Fixed;

            if ((registersRead & bit) == 0 || ((always ? registersWritten : registersWritten | registersMay) & bit) == 0)
            {
                throw Error(number, $"Pushes and pulls read and write {map.Names[stack]}; list it in reads and in writes or may-write.");
            }
        }

        InstructionEffects effects = new()
        {
            IsKnown = true,
            RegistersRead = registersRead,
            RegistersWritten = registersWritten,
            RegistersMayWrite = registersMay,
            FlagsRead = flagsRead,
            FlagsWritten = flagsWritten,
            FlagsMayWrite = flagsMay,
            FlagsSet = set,
            FlagsCleared = cleared,
            FlagsFromOperand = fromOperand,
            FlagsHidden = hidden,
            RegistersHidden = registersHidden,
            OperandBits = operandBits,
            Pushed = pushed,
            Pulled = pulled,
            PushWidth = pushWidth,
            PullWidth = pullWidth,
            MayPush = mayPush,
            MayPull = mayPull,
            StackRegisterPlusOne = (byte)(stack + 1),
            ConditionFlags = conditionFlags,
            ConditionTable = conditionTable
        };

        // Copies between registers are kept now; those naming an operand wait for its encoding.
        List<(int Destination, int Source)> slotCopies = [];
        foreach ((int destination, int source) in copies)
        {
            if (destination >= 0 && source >= 0) { effects = effects.WithCopy(destination, source); }
            else { slotCopies.Add((destination, source)); }
        }

        if (!rules.Effects.TryGetValue(scope, out Dictionary<string, EffectsLine>? scoped))
        {
            scoped = [with(StringComparer.OrdinalIgnoreCase)];
            rules.Effects[scope] = scoped;
        }

        for (int key = first; key < keys; key++)
        {
            string name = tokens[key];
            int colon = name.IndexOf(':');
            if (colon == name.Length - 1 || name.IndexOf(':', colon + 1) >= 0 || scoped.ContainsKey(name))
            {
                throw Error(number, $"Effects for '{name}' are malformed or already given.");
            }

            scoped[name] = new(effects, number)
            {
                ReadSlots = readSlots,
                WriteSlots = writeSlots,
                MayWriteSlots = maySlots,
                PushSlot = pushSlot,
                PullSlot = pullSlot,
                SlotCopies = slotCopies
            };
        }
    }

    private static IsaStateWidth StackWidth(string token) => token switch
    {
        "m" => IsaStateWidth.Accumulator,
        "x" => IsaStateWidth.Index,
        "e" => IsaStateWidth.InterruptFrame,
        _ => IsaStateWidth.Fixed
    };

    // $1 to $8 as 1 to 8, or 0 for any other token.
    private static byte Slot(string token) =>
        token.Length == 2 && token[0] == '$' && token[1] is >= '1' and <= '8' ? (byte)(token[1] - '0') : (byte)0;

    private static bool HasWord(IsaFlag flag, string word)
    {
        foreach (string known in flag.Words)
        {
            if (known == word) { return true; }
        }

        return false;
    }

    private static readonly string[] s_effectKeywords =
        ["reads", "writes", "may-write", "push", "pull", "may-push", "may-pull", "copies", "taken", "none"];

    private static bool IsEffectKeyword(string token) => Array.IndexOf(s_effectKeywords, token) >= 0;

    // A condition's flags and truth table, or null when it is malformed or names more than four flags.
    private static (byte Flags, ushort Table)? Condition(string condition, List<IsaFlag> flags)
    {
        List<List<(int First, int Second, bool Equal)>> terms = [];
        byte involved = 0;
        foreach (string term in condition.Split('|'))
        {
            List<(int First, int Second, bool Equal)> literals = [];
            foreach (string literal in term.Split('&'))
            {
                int not = literal.IndexOf("!=", StringComparison.Ordinal);
                int equals = not >= 0 ? not : literal.IndexOf('=');
                if (equals <= 0) { return null; }
                int first = FlagBit(literal[..equals], flags);
                string right = literal[(equals + (not >= 0 ? 2 : 1))..];

                // A constant is a comparison with bit -1 or -2, for 0 and 1.
                int second = right switch
                {
                    "0" when not < 0 => -1,
                    "1" when not < 0 => -2,
                    _ => FlagBit(right, flags)
                };

                if (first < 0 || second == int.MinValue) { return null; }
                involved |= (byte)(1 << first);
                if (second >= 0) { involved |= (byte)(1 << second); }
                literals.Add((first, second, not < 0));
            }

            terms.Add(literals);
        }

        int count = CountBits(involved);
        if (count > 4) { return null; }
        ushort table = 0;
        for (int row = 0; row < 1 << count; row++)
        {
            // The row's value of each involved flag, in bit order.
            bool[] value = new bool[8];
            int index = 0;
            for (int bit = 0; bit < 8; bit++)
            {
                if ((involved & (1 << bit)) == 0) { continue; }
                value[bit] = (row & (1 << index)) != 0;
                index++;
            }

            bool taken = false;
            foreach (List<(int First, int Second, bool Equal)> literals in terms)
            {
                bool all = true;
                foreach ((int first, int second, bool equal) in literals)
                {
                    bool other = second switch { -1 => false, -2 => true, _ => value[second] };
                    all &= (value[first] == other) == equal;
                }

                taken |= all;
            }

            if (taken) { table |= (ushort)(1 << row); }
        }

        return (involved, table);
    }

    // A flag's bit by its word, or by its name when it has none; int.MinValue when there is no such flag.
    private static int FlagBit(string name, List<IsaFlag> flags)
    {
        int found = flags.FindIndex(flag => HasWord(flag, name) || (flag.Words.Count == 0 && flag.Name == name));
        return found < 0 ? int.MinValue : flags[found].Bit;
    }

    // A side of a copy: a register without parts by its bit, or an operand slot as minus its number.
    private static int CopySide(string token, EffectRegisterMap map, int number)
    {
        if (Slot(token) is var slot && slot != 0) { return -slot; }
        int bit = map.SingleBit(token, number);
        return bit >= 0 ? bit : int.MinValue;
    }

    // Each effects line names a known set, and some encoding takes it, so a misspelling or a line every set
    // overrides fails.
    private static void CheckEffects(IsaRules rules, Dictionary<string, InstructionSet> sets)
    {
        foreach (KeyValuePair<string, Dictionary<string, EffectsLine>> scope in rules.Effects)
        {
            if (scope.Key.Length != 0 && !sets.ContainsKey(scope.Key))
            {
                throw Error(0, $"Effects name an unknown instruction set '{scope.Key}'.");
            }

            foreach (KeyValuePair<string, EffectsLine> entry in scope.Value)
            {
                if (!entry.Value.Used)
                {
                    throw Error(entry.Value.Line, $"No encoding takes the effects for '{entry.Key}'.");
                }
            }
        }
    }

    // The number of bits set; the generators' netstandard2.0 has no BitOperations.
    private static int CountBits(byte value)
    {
        int count = 0;
        for (; value != 0; value &= (byte)(value - 1)) { count++; }
        return count;
    }
}
