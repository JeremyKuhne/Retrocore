// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Isa;

/// <summary>
///  What one description file says about a CPU family, shared by each of its instruction sets.
/// </summary>
public sealed class IsaDescription
{
    private readonly int _addressBits = 16;

    /// <summary>
    ///  Gets the byte order.
    /// </summary>
    public Endianness Endianness { get; init; }

    /// <summary>
    ///  Gets the default address width, in bits, from 8 to 32. A set can override it.
    /// </summary>
    /// <exception cref="ArgumentOutOfRangeException">The width is outside 8 to 32.</exception>
    public int AddressBits
    {
        get => _addressBits;
        init => _addressBits = value is >= 8 and <= 32
            ? value
            : throw new ArgumentOutOfRangeException(nameof(value), value, "An address is 8 to 32 bits wide.");
    }

    /// <summary>
    ///  Gets the mask of an address's bits, where an address computed past the top wraps, such as <c>$FFFF</c> for
    ///  a 16-bit bus or <c>$FFFFFF</c> for the 68000's 24-bit bus.
    /// </summary>
    public uint AddressMask => uint.MaxValue >> (32 - AddressBits);

    /// <summary>
    ///  Gets the number of hex digits that show any address, such as 4 for a 16-bit bus or 6 for a 24-bit bus.
    /// </summary>
    public int AddressDigits => (AddressBits + 3) / 4;

    /// <summary>
    ///  Gets the explicit PC-wrap width, or null to use the instruction set's address width.
    /// </summary>
    internal int? PcWrapBits { get; init; }

    /// <summary>
    ///  Gets the named views of architectural registers.
    /// </summary>
    internal IReadOnlyList<IsaRegisterAlias> RegisterAliases { get; init; } = [];

    /// <summary>
    ///  Gets the standalone register holding the emulation bit, if any.
    /// </summary>
    internal string? EmulationRegister { get; init; }

    /// <summary>
    ///  Gets native-mode vector locations, keyed by their source.
    /// </summary>
    internal IReadOnlyDictionary<string, uint> NativeVectors { get; init; } = new Dictionary<string, uint>();

    /// <summary>
    ///  Gets emulation-mode vector locations, keyed by their source.
    /// </summary>
    internal IReadOnlyDictionary<string, uint> EmulationVectors { get; init; } = new Dictionary<string, uint>();

    /// <summary>
    ///  Gets the registers.
    /// </summary>
    public IReadOnlyList<IsaRegister> Registers { get; init; } = [];

    /// <summary>
    ///  Gets the flags.
    /// </summary>
    public IReadOnlyList<IsaFlag> Flags { get; init; } = [];

    /// <summary>
    ///  Gets the registers <see cref="InstructionEffects"/> keeps its register bits on, by bit: the registers
    ///  line's, in its order, then the parts a <c>parts</c> line adds, such as the Z80's IXH. Empty when the
    ///  description has no effects lines.
    /// </summary>
    public IReadOnlyList<string> EffectRegisters { get; init; } = [];

    /// <summary>
    ///  Gets the bits of <see cref="EffectRegisters"/> a register name stands for, to test an
    ///  <see cref="InstructionEffects"/>'s registers with: one bit for a register, its parts' bits for a register
    ///  with parts, such as HL's H and L.
    /// </summary>
    /// <param name="name">The register, part or alias with a representable effect mask.</param>
    /// <returns>The bits, or 0 when the name is no register, or the description has no effects lines.</returns>
    public uint RegisterMask(string name) => EffectMasks is { } masks && masks.TryGetValue(name, out uint mask) ? mask : 0;

    /// <summary>
    ///  Gets the masks <see cref="RegisterMask"/> reads.
    /// </summary>
    internal IReadOnlyDictionary<string, uint>? EffectMasks { get; init; }

    /// <summary>
    ///  Gets the operand forms, indexed by ID; their order is the order operands are matched in.
    /// </summary>
    public IReadOnlyList<OperandForm> Forms { get; init; } = [];

    /// <summary>
    ///  Gets the addresses of the hardware vectors, pointers to code such as the 6502's reset vector, in the
    ///  order analysis follows them.
    /// </summary>
    public IReadOnlyList<uint> Vectors { get; init; } = [];

    /// <summary>
    ///  Gets the fixed addresses where the hardware starts code, such as the Z80's reset, restarts and NMI.
    /// </summary>
    public IReadOnlyList<uint> EntryPoints { get; init; } = [];

    /// <summary>
    ///  Gets whether leading <c>&lt;</c> and <c>&gt;</c> prefixes on address operands force narrow and wide modes.
    /// </summary>
    public bool AngleWidths { get; init; }

    /// <summary>
    ///  Gets the instruction sets the file defines, by name.
    /// </summary>
    public IReadOnlyDictionary<string, InstructionSet> InstructionSets { get; internal set; } =
        new Dictionary<string, InstructionSet>();

    /// <summary>
    ///  Finds a form by name.
    /// </summary>
    /// <param name="name">The name.</param>
    /// <returns>The form, or null.</returns>
    public OperandForm? Form(string name)
    {
        Dictionary<string, OperandForm>? byName = _byName;
        if (byName is null)
        {
            byName = [with(StringComparer.Ordinal)];
            foreach (OperandForm form in Forms)
            {
                if (!byName.ContainsKey(form.Name)) { byName.Add(form.Name, form); }
            }

            _byName = byName;
        }

        return byName.TryGetValue(name, out OperandForm? found) ? found : null;
    }

    private Dictionary<string, OperandForm>? _byName;
}
