// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Isa;

/// <summary>
///  The <c>[isa]</c> settings that shape each instruction set built from a description.
/// </summary>
internal sealed class IsaRules
{
    /// <summary>
    ///  Gets or sets the explicit PC-wrap width.
    /// </summary>
    internal (int Bits, int Line)? PcWrap { get; set; }

    /// <summary>
    ///  Gets the address width overrides, by set name.
    /// </summary>
    internal Dictionary<string, int> SetAddressBits { get; } = [with(StringComparer.OrdinalIgnoreCase)];

    /// <summary>
    ///  Gets the debugger-visible register views.
    /// </summary>
    internal List<IsaRegisterAlias> RegisterAliases { get; } = [];

    /// <summary>
    ///  Gets or sets the name of the emulation bit's register.
    /// </summary>
    internal string? EmulationRegister { get; set; }

    /// <summary>
    ///  Gets the native-mode vectors by name.
    /// </summary>
    internal Dictionary<string, uint> NativeVectors { get; } = [with(StringComparer.OrdinalIgnoreCase)];

    /// <summary>
    ///  Gets the emulation-mode vectors by name.
    /// </summary>
    internal Dictionary<string, uint> EmulationVectors { get; } = [with(StringComparer.OrdinalIgnoreCase)];

    /// <summary>
    ///  Gets the instructions whose mnemonic ends in the bit number held in opcode bits 4-6.
    /// </summary>
    internal HashSet<string> BitSuffix { get; } = [with(StringComparer.OrdinalIgnoreCase)];

    /// <summary>
    ///  Gets the opcodes, each a number with its first byte lowest, that win over earlier encodings of their mnemonic and
    ///  form, except an undocumented one over a documented one.
    /// </summary>
    internal HashSet<uint> Preferred { get; } = [];

    /// <summary>
    ///  Gets the flow class of each instruction (<c>JSR</c>), or of one of its forms (<c>JMP:AbsoluteIndirect</c>).
    /// </summary>
    internal Dictionary<string, InstructionFlow> Flows { get; } = [with(StringComparer.OrdinalIgnoreCase)];

    /// <summary>
    ///  Gets how each instruction (<c>STA</c>), or one of its forms (<c>LD:StoreA</c>), that does not only read
    ///  accesses its memory operand.
    /// </summary>
    internal Dictionary<string, MemoryAccess> Access { get; } = [with(StringComparer.OrdinalIgnoreCase)];

    /// <summary>
    ///  Gets the register and flag effects by scope, the empty name for the description's and a set's name for
    ///  its own, then by <c>Mnemonic</c>, <c>Mnemonic:Form</c> or <c>:Form</c>.
    /// </summary>
    internal Dictionary<string, Dictionary<string, EffectsLine>> Effects { get; } =
        [with(StringComparer.OrdinalIgnoreCase)];

    /// <summary>
    ///  Gets or sets the registers effects are kept on, made by the first <c>parts</c>, <c>stack</c> or
    ///  <c>effects</c> line.
    /// </summary>
    internal EffectRegisterMap? EffectRegisters { get; set; }

    /// <summary>
    ///  Gets whether an opcode line may name a form the <c>[forms]</c> section does not declare, which then
    ///  is a literal form whose pattern is its name, such as <c>A,[HL]</c>.
    /// </summary>
    internal bool LiteralForms { get; set; }

    /// <summary>
    ///  Gets the addresses of the hardware vectors, pointers to code, in the order analysis follows them.
    /// </summary>
    internal List<uint> Vectors { get; } = [];

    /// <summary>
    ///  Gets the fixed addresses where the hardware starts code, such as the Z80's restarts.
    /// </summary>
    internal List<uint> EntryPoints { get; } = [];

    /// <summary>
    ///  Gets the entry points of one instruction set, by its name, beyond the description's.
    /// </summary>
    internal Dictionary<string, List<(uint Address, int Line)>> SetEntryPoints { get; } =
        [with(StringComparer.OrdinalIgnoreCase)];

    /// <summary>
    ///  Gets the fixed target of an instruction whose opcode implies it, by <c>Mnemonic</c> or
    ///  <c>Mnemonic:Form</c>, with its source line for validation when selected by an encoding.
    /// </summary>
    internal Dictionary<string, (uint Address, int Line)> Targets { get; } = [with(StringComparer.OrdinalIgnoreCase)];

    /// <summary>
    ///  Gets the unscoped vectors and entry points with their source lines, to check against each set's <c>address-bits</c>.
    /// </summary>
    internal List<(uint Address, int Line)> AddressLines { get; } = [];

    /// <summary>
    ///  Gets the instructions, by <c>Mnemonic</c> or <c>Mnemonic:Form</c>, that the <c>conditional</c> line marks.
    /// </summary>
    internal HashSet<string> Conditional { get; } = [with(StringComparer.OrdinalIgnoreCase)];

    /// <summary>
    ///  Gets the instruction sets whose indirect pointers do not carry into the high byte's page.
    /// </summary>
    internal HashSet<string> IndirectPageWrap { get; } = [with(StringComparer.OrdinalIgnoreCase)];

    /// <summary>
    ///  Gets whether leading <c>&lt;</c> and <c>&gt;</c> prefixes force narrow and wide addressing, as on Motorola CPUs.
    /// </summary>
    internal bool AngleWidths { get; set; }

    /// <summary>
    ///  Gets alternate mnemonic names mapped to their canonical mnemonic, such as <c>LSL</c> for <c>ASL</c>.
    /// </summary>
    internal Dictionary<string, string> Aliases { get; } = [with(StringComparer.OrdinalIgnoreCase)];

    /// <summary>
    ///  Checks that the PC width, vectors and applicable entry points fit the address bus.
    /// </summary>
    /// <param name="addressBits">The width of the address bus.</param>
    /// <param name="set">The set's name, or null when the description has no sets.</param>
    /// <param name="scopes">The set and its bases, whose entry points apply to it.</param>
    internal void ValidateAddresses(int addressBits, string? set, IReadOnlyList<string> scopes)
    {
        if (PcWrap is { } wrap && wrap.Bits > addressBits)
        {
            string context = set is null ? "" : $" of instruction set '{set}'";
            throw new FormatException($"Line {wrap.Line}: PC wrap width exceeds address-bits {addressBits}{context}.");
        }

        Check(AddressLines);
        foreach (string scope in scopes)
        {
            if (SetEntryPoints.TryGetValue(scope, out var points)) { Check(points); }
        }

        void Check(List<(uint Address, int Line)> addresses)
        {
            foreach (var address in addresses)
            {
                ValidateAddress(address, addressBits, set);
            }
        }
    }

    /// <summary>
    ///  Checks a declared address at the point it applies to a set.
    /// </summary>
    /// <param name="declaration">The address and the line that declares it.</param>
    /// <param name="addressBits">The width of the address bus.</param>
    /// <param name="set">The set's name, or null when the description has no sets.</param>
    internal static void ValidateAddress((uint Address, int Line) declaration, int addressBits, string? set)
    {
        if (declaration.Address > (uint.MaxValue >> (32 - addressBits)))
        {
            string context = set is null ? "" : $" of instruction set '{set}'";
            throw new FormatException(
                $"Line {declaration.Line}: Address {declaration.Address:X} is wider than address-bits {addressBits}{context}.");
        }
    }
}
