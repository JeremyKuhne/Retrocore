// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.I80286;
using Retrocore.Cpu.I8086;
using Retrocore.Cpu.Tms9900;
using Retrocore.Isa;

namespace Retrocore.Hosting.Project;

/// <summary>
///  A CPU a project or target can name, with the instruction set <c>.cpu</c> selects for it and the CPUs whose code
///  it also runs.
/// </summary>
/// <remarks>
///  <para>
///   Compatibility follows supersets: <c>6502</c> code runs on every 65C02, the 65SC02's instructions (the
///   <c>65c02</c> baseline) on the Rockwell and WDC parts, the Rockwell's bit instructions on the W65C02S,
///   <c>8080</c> code on the 8085 and the Z80, the Z80's on the R800, and <c>6809</c> code on the 6309.
///  </para>
/// </remarks>
internal sealed class ProjectCpu
{
    private readonly string[] _runs;

    private ProjectCpu(string name, string assemblerName, params string[] runs)
    {
        Name = name;
        AssemblerName = assemblerName;
        _runs = [name, .. runs];
    }

    /// <summary>
    ///  Gets the NMOS 6502.
    /// </summary>
    internal static ProjectCpu Mos6502 { get; } = new("6502", "Mos6502");

    /// <summary>
    ///  Gets the CMOS instructions every 65C02 has, the 65SC02's. The NCR part of the IIc and IIc Plus has no more.
    /// </summary>
    internal static ProjectCpu Cmos65C02 { get; } = new("65c02", "65SC02", "6502");

    /// <summary>
    ///  Gets the Rockwell R65C02, with the bit instructions, as the enhanced IIe runs it.
    /// </summary>
    internal static ProjectCpu Rockwell65C02 { get; } = new("r65c02", "Rockwell65C02", "6502", "65c02");

    /// <summary>
    ///  Gets the WDC W65C02S, with <c>WAI</c> and <c>STP</c> as well.
    /// </summary>
    internal static ProjectCpu Wdc65C02 { get; } = new("w65c02", "Wdc65C02", "6502", "65c02", "r65c02");

    /// <summary>
    ///  Gets the WDC W65C816, whose emulation mode has every instruction of the 65SC02 but none of Rockwell's bit
    ///  instructions.
    /// </summary>
    internal static ProjectCpu W65C816 { get; } = new("w65c816", "W65C816", "6502", "65c02");

    /// <summary>
    ///  Gets the Intel 8080.
    /// </summary>
    internal static ProjectCpu I8080 { get; } = new("8080", "I8080");

    /// <summary>
    ///  Gets the Intel 8085.
    /// </summary>
    internal static ProjectCpu I8085 { get; } = new("8085", "I8085", "8080");

    /// <summary>
    ///  Gets the Zilog Z80.
    /// </summary>
    internal static ProjectCpu Z80 { get; } = new("z80", "Z80", "8080");

    /// <summary>
    ///  Gets the R800 of the MSX turbo R.
    /// </summary>
    internal static ProjectCpu R800 { get; } = new("r800", "R800", "8080", "z80");

    /// <summary>
    ///  Gets the Motorola 6809.
    /// </summary>
    internal static ProjectCpu M6809 { get; } = new("6809", "M6809");

    /// <summary>
    ///  Gets the Hitachi 6309, which a Color Computer or a Dragon can have in the 6809's place.
    /// </summary>
    internal static ProjectCpu HD6309 { get; } = new("6309", "HD6309", "6809");

    /// <summary>
    ///  Gets the Motorola 6800, whose code the 6809 does not run: their encodings differ.
    /// </summary>
    internal static ProjectCpu M6800 { get; } = new("6800", "M6800");

    /// <summary>
    ///  Gets the Motorola 68000.
    /// </summary>
    internal static ProjectCpu M68000 { get; } = new("68000", "M68000");

    /// <summary>
    ///  Gets the Texas Instruments TMS 9900.
    /// </summary>
    internal static ProjectCpu Tms9900 { get; } = new("tms9900", "TMS9900");

    /// <summary>
    ///  Gets the Intel 8088, whose instructions are the 8086's.
    /// </summary>
    internal static ProjectCpu I8088 { get; } = new("8088", "I8086");

    /// <summary>
    ///  Gets the Intel 80286. Only a target that builds a ROM can name it, so it is not among <see cref="All"/>.
    /// </summary>
    internal static ProjectCpu I80286 { get; } = new("80286", I80286Isa.Name, "8088");

    /// <summary>
    ///  Gets GPL, which the TI-99's console interprets from its GROMs. As with the 80286, only a target that builds a ROM can
    ///  name it.
    /// </summary>
    internal static ProjectCpu Gpl { get; } = new("gpl", GplIsa.Name);

    /// <summary>
    ///  Gets every CPU a project can name.
    /// </summary>
    internal static IReadOnlyList<ProjectCpu> All { get; } =
        [Mos6502, Cmos65C02, Rockwell65C02, Wdc65C02, W65C816, I8080, I8085, Z80, R800, M6809, HD6309, M6800, M68000, Tms9900, I8088];

    /// <summary>
    ///  Gets the name a project gives it, such as <c>6502</c> or <c>z80</c>.
    /// </summary>
    internal string Name { get; }

    /// <summary>
    ///  Gets the instruction set's name as <c>.cpu</c> selects it, such as <c>Mos6502</c>.
    /// </summary>
    internal string AssemblerName { get; }

    /// <summary>
    ///  Finds a CPU by the name a project gives it or by its instruction set's name, in any case.
    /// </summary>
    /// <param name="name">The name, such as <c>65c02</c> or <c>Rockwell65C02</c>.</param>
    /// <returns>The CPU, or null for a name that is neither.</returns>
    internal static ProjectCpu? Find(string name) => All.FirstOrDefault(cpu =>
        string.Equals(cpu.Name, name, StringComparison.OrdinalIgnoreCase)
            || string.Equals(cpu.AssemblerName, name, StringComparison.OrdinalIgnoreCase)
            || (cpu == Cmos65C02 && string.Equals(name, nameof(ProcessorVariant.Ncr65C02), StringComparison.OrdinalIgnoreCase)));

    /// <summary>
    ///  Finds a CPU by the name a project gives it, exactly as the schema lists it.
    /// </summary>
    /// <param name="name">The name, such as <c>65c02</c>.</param>
    /// <returns>The CPU, or null for a name a project cannot give.</returns>
    internal static ProjectCpu? Named(string name) => All.FirstOrDefault(cpu => cpu.Name == name);

    /// <summary>
    ///  Tests a source's CPU against a machine's CPUs, leaving unknown and macro-only names to the assembler.
    /// </summary>
    /// <param name="name">The source's CPU name.</param>
    /// <param name="machineCpus">The machine's CPU names.</param>
    /// <returns>Whether the source can use the name on the machine.</returns>
    internal static bool Allows(string name, IReadOnlyList<string> machineCpus)
    {
        ProjectCpu? requested = Find(name);
        if (machineCpus.Any(machine =>
            string.Equals(machine, name, StringComparison.OrdinalIgnoreCase)

                // Only a ROM names the 80286, so it is not in the list. It has other instructions in place
                // of the few that Intel didn't document for the 8086, such as POP CS.
                || (machine == I80286Isa.Name && string.Equals(name, I8086Isa.Name, StringComparison.OrdinalIgnoreCase))
                || (requested is not null && Find(machine)?.Runs(requested) == true)))
        {
            return true;
        }

        return requested is null
            && (!CpuCatalog.InstructionSets.TryGetValue(name, out InstructionSet? set) || set.IsMacroOnly);
    }

    /// <summary>
    ///  Tests whether this CPU runs another's code: whether it has every instruction the other has.
    /// </summary>
    /// <param name="other">The other CPU.</param>
    /// <returns>Whether it does; a CPU runs its own code.</returns>
    internal bool Runs(ProjectCpu other) => _runs.Contains(other.Name);

    /// <inheritdoc/>
    public override string ToString() => Name;
}