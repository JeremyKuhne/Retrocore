// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Isa;

/// <summary>
///  The registers effects are kept on, as bits: the registers line's, in its order, then the parts a
///  <c>parts</c> line adds, such as the Z80's IXH. A register with parts, such as HL, has no bit of its own and
///  stands for its parts' bits.
/// </summary>
internal sealed class EffectRegisterMap
{
    private HashSet<string>? _unrepresentable;

    private EffectRegisterMap()
    {
    }

    /// <summary>
    ///  Gets the register names by bit.
    /// </summary>
    internal List<string> Names { get; } = [];

    /// <summary>
    ///  Gets the bits each register name stands for.
    /// </summary>
    internal Dictionary<string, uint> Masks { get; } = [with(StringComparer.Ordinal)];

    /// <summary>
    ///  Gets the bit of the register that holds the flags, or -1.
    /// </summary>
    internal int FlagsRegister { get; private set; } = -1;

    /// <summary>
    ///  Gets every flag's bit in the flags register.
    /// </summary>
    internal byte AllFlags { get; private set; }

    /// <summary>
    ///  Gets or sets the bit of the stack register <c>push</c> and <c>pull</c> use unless they name another, or -1.
    /// </summary>
    internal int Stack { get; set; } = -1;

    /// <summary>
    ///  Gets or sets whether an effects line has used the map, after which parts may not change it.
    /// </summary>
    internal bool InUse { get; set; }

    /// <summary>
    ///  Builds the map of a registers line and its flags.
    /// </summary>
    /// <param name="registers">The registers.</param>
    /// <param name="flags">The flags, all bits of one 8-bit register.</param>
    /// <returns>The map, or null when the flags are not of one register of the line.</returns>
    internal static EffectRegisterMap? Create(List<IsaRegister> registers, List<IsaFlag> flags)
    {
        if (flags.Count == 0) { return null; }
        EffectRegisterMap map = new();
        foreach (IsaRegister register in registers) { map.Add(register.Name); }
        foreach (IsaFlag flag in flags)
        {
            int register = registers.FindIndex(known => known.Name == flag.Register);
            if (flag.Bit is < 0 or > 7 || register < 0 || (map.FlagsRegister >= 0 && register != map.FlagsRegister))
            {
                return null;
            }

            map.FlagsRegister = register;
            map.AllFlags |= (byte)(1 << flag.Bit);
        }

        return map;
    }

    /// <summary>
    ///  Gets the bits a register name stands for.
    /// </summary>
    /// <param name="name">The register's name.</param>
    /// <returns>The bits, or 0 when no register has the name.</returns>
    internal uint Mask(string name) => Masks.TryGetValue(name, out uint mask) ? mask : 0;

    /// <summary>
    ///  Looks up an effect register, rejecting an alias that the effect bits cannot describe.
    /// </summary>
    /// <param name="name">The name used by the effects.</param>
    /// <param name="line">The effects declaration's line number.</param>
    /// <returns>The mask, or zero when the name is not a register or alias.</returns>
    internal uint EffectMask(string name, int line) => IsUnrepresentableAlias(name)
        ? throw new FormatException($"Line {line}: Register alias '{name}' does not cover whole effect-register parts.")
        : Mask(name);

    /// <summary>
    ///  Gets whether an explicit alias cannot be represented by the effect bits.
    /// </summary>
    /// <param name="name">The register name or alias.</param>
    /// <returns>Whether the alias is declared but does not cover whole effect-register parts.</returns>
    internal bool IsUnrepresentableAlias(string name) => _unrepresentable?.Contains(name) == true;

    /// <summary>
    ///  Looks up a register or alias that stands for exactly one effect register.
    /// </summary>
    /// <param name="name">The name used by the effects.</param>
    /// <param name="line">The effects declaration's line number.</param>
    /// <returns>The effect register's bit, or -1 when the name is unknown or stands for none or several.</returns>
    internal int SingleBit(string name, int line)
    {
        uint mask = EffectMask(name, line);
        if (mask == 0 || (mask & (mask - 1)) != 0) { return -1; }
        int bit = 0;
        while ((mask >>= 1) != 0) { bit++; }
        return bit;
    }

    /// <summary>
    ///  Gets the flags a register mask holds: every flag when it holds the flags register.
    /// </summary>
    /// <param name="mask">The register bits.</param>
    /// <returns>The flag bits.</returns>
    internal byte FlagsOf(uint mask) => FlagsRegister >= 0 && (mask & (1u << FlagsRegister)) != 0 ? AllFlags : (byte)0;

    /// <summary>
    ///  Makes a register stand for its parts, adding a bit for each part the registers line lacks.
    /// </summary>
    /// <param name="whole">The register, such as <c>HL</c>.</param>
    /// <param name="parts">Its parts, such as <c>H</c> and <c>L</c>.</param>
    /// <returns>Why it cannot, or null.</returns>
    internal string? AddParts(string whole, IReadOnlyList<string> parts)
    {
        if (!Masks.TryGetValue(whole, out uint own) || own != 1u << Names.IndexOf(whole))
        {
            return $"'{whole}' must be a register of the registers line, given its parts once.";
        }

        if (FlagsRegister >= 0 && own == 1u << FlagsRegister)
        {
            return $"The flags register '{whole}' cannot be split into effect parts.";
        }

        foreach (KeyValuePair<string, uint> parent in Masks)
        {
            if (parent.Key != whole && (parent.Value & own) != 0)
            {
                return $"Part '{whole}' of '{parent.Key}' must be a single register.";
            }
        }

        uint mask = 0;
        foreach (string part in parts)
        {
            if (part == whole || (Masks.TryGetValue(part, out uint bits) && bits != 1u << Names.IndexOf(part)))
            {
                return $"Part '{part}' of '{whole}' must be a single register.";
            }

            if (!Masks.ContainsKey(part) && !Add(part)) { return "Effects describe at most 32 registers and parts."; }
            mask |= Masks[part];
        }

        Masks[whole] = mask;
        return null;
    }

    /// <summary>
    ///  Makes aliases stand for their underlying registers or parts in effect declarations.
    /// </summary>
    /// <param name="registers">The declared registers.</param>
    /// <param name="aliases">The debugger-visible register views.</param>
    internal void AddAliases(IReadOnlyList<IsaRegister> registers, IReadOnlyList<IsaRegisterAlias> aliases)
    {
        foreach (IsaRegisterAlias alias in aliases)
        {
            _unrepresentable?.Remove(alias.Name);
            int part = Names.IndexOf(alias.Name);
            foreach (IsaRegister register in registers)
            {
                if (register.Name != alias.Register) { continue; }
                uint whole = Mask(register.Name);
                uint mask;
                if (part >= 0)
                {
                    mask = 1u << part;
                    if ((whole & mask) == 0
                        || registers.Any(candidate => candidate.Name != alias.Register && (Mask(candidate.Name) & mask) != 0))
                    {
                        throw new FormatException(
                            $"Line {alias.Line}: Effect-register part '{alias.Name}' must belong only to its backing register '{alias.Register}'.");
                    }

                    CheckPartOverlap(alias, whole, aliases);
                }
                else
                {
                    mask = alias.Offset == 0 && alias.Bits == register.Bits ? whole : PartsOfAlias(alias, whole, aliases);
                }

                if (mask != 0)
                {
                    Masks[alias.Name] = mask;
                }
                else
                {
                    Masks.Remove(alias.Name);
                    (_unrepresentable ??= [with(StringComparer.Ordinal)]).Add(alias.Name);
                }

                break;
            }
        }

        CheckPartCoverage(registers, aliases);
    }

    private void CheckPartCoverage(IReadOnlyList<IsaRegister> registers, IReadOnlyList<IsaRegisterAlias> aliases)
    {
        foreach (IsaRegister register in registers)
        {
            uint parts = Mask(register.Name);
            int line = 0;
            foreach (IsaRegisterAlias alias in aliases)
            {
                if (alias.Register != register.Name) { continue; }
                int part = Names.IndexOf(alias.Name);
                if (part < 0 || (parts & (1u << part)) == 0) { continue; }
                line = alias.Line;
                break;
            }

            // Legacy partitions without explicit aliases have no declared bit layout.
            if (line == 0) { continue; }
            int bits = 0;
            for (int part = 0; part < Names.Count; part++)
            {
                if ((parts & (1u << part)) != 0) { bits += RegisterWidth(Names[part], registers, aliases); }
            }

            if (bits != register.Bits)
            {
                throw new FormatException($"Line {line}: Explicit effect-register parts do not cover the whole register '{register.Name}'.");
            }
        }
    }

    /// <summary>
    ///  Gets a declared register or alias width, or eight bits for an unsized part.
    /// </summary>
    /// <param name="name">The effect register or part.</param>
    /// <param name="registers">The declared registers.</param>
    /// <param name="aliases">The declared register aliases.</param>
    /// <returns>The width in bits.</returns>
    internal static int RegisterWidth(string name, IReadOnlyList<IsaRegister> registers, IReadOnlyList<IsaRegisterAlias> aliases)
    {
        foreach (IsaRegister register in registers)
        {
            if (register.Name == name) { return register.Bits; }
        }

        foreach (IsaRegisterAlias alias in aliases)
        {
            if (alias.Name == name) { return alias.Bits; }
        }

        return 8;
    }

    private void CheckPartOverlap(IsaRegisterAlias alias, uint whole, IReadOnlyList<IsaRegisterAlias> aliases)
    {
        int end = alias.Offset + alias.Bits;
        foreach (IsaRegisterAlias other in aliases)
        {
            if (other.Name == alias.Name) { break; }
            if (other.Register != alias.Register || other.Offset >= end || other.Offset + other.Bits <= alias.Offset)
            {
                continue;
            }

            int part = Names.IndexOf(other.Name);
            if (part >= 0 && (whole & (1u << part)) != 0)
            {
                throw new FormatException(
                    $"Line {alias.Line}: Effect-register parts '{other.Name}' and '{alias.Name}' overlap in '{alias.Register}'.");
            }
        }
    }

    private uint PartsOfAlias(IsaRegisterAlias alias, uint whole, IReadOnlyList<IsaRegisterAlias> aliases)
    {
        int end = alias.Offset + alias.Bits;
        uint knownParts = 0;
        List<(int Start, int End, uint Bit)> covered = [];
        foreach (IsaRegisterAlias part in aliases)
        {
            if (part.Register != alias.Register || part.Name == alias.Register) { continue; }
            int index = Names.IndexOf(part.Name);
            if (index < 0 || (whole & (1u << index)) == 0) { continue; }

            uint bit = 1u << index;
            knownParts |= bit;
            int partEnd = part.Offset + part.Bits;
            if (partEnd <= alias.Offset || part.Offset >= end) { continue; }
            if (part.Offset < alias.Offset || partEnd > end) { return 0; }
            covered.Add((part.Offset, partEnd, bit));
        }

        // A legacy pair such as HL can list parts without defining their bit positions.
        if (knownParts != whole) { return 0; }
        covered.Sort(static (left, right) => left.Start.CompareTo(right.Start));
        uint mask = 0;
        int next = alias.Offset;
        foreach ((int start, int partEnd, uint bit) in covered)
        {
            if (start != next) { return 0; }
            mask |= bit;
            next = partEnd;
        }

        return next == end ? mask : 0;
    }

    private bool Add(string name)
    {
        if (Names.Count == 32) { return false; }
        Masks[name] = 1u << Names.Count;
        Names.Add(name);
        return true;
    }
}
