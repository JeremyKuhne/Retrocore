// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M68030;

/// <summary>
///  The 68030's programmer-visible registers, but for those of its memory management unit.
/// </summary>
/// <remarks>
///  <para>
///   A7 is one of the three stack pointers: the user's in user mode, and in supervisor mode the master stack pointer
///   or the interrupt stack pointer, as <see cref="StatusRegister"/>'s M bit has it.
///  </para>
/// </remarks>
public record struct M68030Registers
{
    /// <summary>
    ///  Gets or sets data register D0.
    /// </summary>
    public uint D0 { get; set; }

    /// <summary>
    ///  Gets or sets data register D1.
    /// </summary>
    public uint D1 { get; set; }

    /// <summary>
    ///  Gets or sets data register D2.
    /// </summary>
    public uint D2 { get; set; }

    /// <summary>
    ///  Gets or sets data register D3.
    /// </summary>
    public uint D3 { get; set; }

    /// <summary>
    ///  Gets or sets data register D4.
    /// </summary>
    public uint D4 { get; set; }

    /// <summary>
    ///  Gets or sets data register D5.
    /// </summary>
    public uint D5 { get; set; }

    /// <summary>
    ///  Gets or sets data register D6.
    /// </summary>
    public uint D6 { get; set; }

    /// <summary>
    ///  Gets or sets data register D7.
    /// </summary>
    public uint D7 { get; set; }

    /// <summary>
    ///  Gets or sets address register A0.
    /// </summary>
    public uint A0 { get; set; }

    /// <summary>
    ///  Gets or sets address register A1.
    /// </summary>
    public uint A1 { get; set; }

    /// <summary>
    ///  Gets or sets address register A2.
    /// </summary>
    public uint A2 { get; set; }

    /// <summary>
    ///  Gets or sets address register A3.
    /// </summary>
    public uint A3 { get; set; }

    /// <summary>
    ///  Gets or sets address register A4.
    /// </summary>
    public uint A4 { get; set; }

    /// <summary>
    ///  Gets or sets address register A5.
    /// </summary>
    public uint A5 { get; set; }

    /// <summary>
    ///  Gets or sets address register A6.
    /// </summary>
    public uint A6 { get; set; }

    /// <summary>
    ///  Gets or sets the user stack pointer, which is A7 in user mode.
    /// </summary>
    public uint UserStackPointer { get; set; }

    /// <summary>
    ///  Gets or sets the interrupt stack pointer, which is A7 in supervisor mode with the M bit clear, as it is for
    ///  software written for the 68000.
    /// </summary>
    public uint InterruptStackPointer { get; set; }

    /// <summary>
    ///  Gets or sets the master stack pointer, which is A7 in supervisor mode with the M bit set.
    /// </summary>
    public uint MasterStackPointer { get; set; }

    /// <summary>
    ///  Gets or sets the address of the next instruction.
    /// </summary>
    public uint ProgramCounter { get; set; }

    /// <summary>
    ///  Gets or sets the status register. The processor reads the bits it doesn't have as zero; those it has are
    ///  <see cref="M68030StatusBits.Implemented"/>.
    /// </summary>
    public ushort StatusRegister { get; set; }

    /// <summary>
    ///  Gets or sets the vector base register, the address of the exception vectors.
    /// </summary>
    public uint VectorBase { get; set; }

    /// <summary>
    ///  Gets or sets SFC, the function code that <c>MOVES</c> reads with.
    /// </summary>
    public byte SourceFunctionCode { get; set; }

    /// <summary>
    ///  Gets or sets DFC, the function code that <c>MOVES</c> writes with.
    /// </summary>
    public byte DestinationFunctionCode { get; set; }

    /// <summary>
    ///  Gets or sets CACR, the cache control register. Setting it here clears no cache.
    /// </summary>
    public uint CacheControl { get; set; }

    /// <summary>
    ///  Gets or sets CAAR, the cache address register, which names the entry that CACR clears.
    /// </summary>
    public uint CacheAddress { get; set; }

    /// <summary>
    ///  Gets or sets CRP, the CPU root pointer: the limit and type of the first translation table, and its address.
    /// </summary>
    public ulong CpuRootPointer { get; set; }

    /// <summary>
    ///  Gets or sets SRP, the supervisor root pointer.
    /// </summary>
    public ulong SupervisorRootPointer { get; set; }

    /// <summary>
    ///  Gets or sets TC, the translation control register. With fields that don't add up, its enable bit stays clear.
    /// </summary>
    public uint TranslationControl { get; set; }

    /// <summary>
    ///  Gets or sets TT0, the first transparent translation register.
    /// </summary>
    public uint TransparentTranslation0 { get; set; }

    /// <summary>
    ///  Gets or sets TT1, the second transparent translation register.
    /// </summary>
    public uint TransparentTranslation1 { get; set; }

    /// <summary>
    ///  Gets or sets MMUSR, the memory management unit's status register.
    /// </summary>
    public ushort TranslationStatus { get; set; }

    /// <summary>
    ///  Gets the active stack pointer.
    /// </summary>
    public readonly uint A7 => (StatusRegister & M68030StatusBits.Supervisor) == 0 ? UserStackPointer
        : (StatusRegister & M68030StatusBits.Master) != 0 ? MasterStackPointer : InterruptStackPointer;
}
