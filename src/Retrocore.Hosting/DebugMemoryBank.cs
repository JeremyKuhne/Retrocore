// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  Storage a memory reference can name directly, whatever the memory map, such as the IIe's auxiliary RAM: an
///  address space of bytes at the CPU addresses they answer at.
/// </summary>
/// <remarks>
///  <para>
///   A bank's addresses are the CPU addresses its bytes answer at when it is mapped, so <c>aux:$0400</c> is the
///   byte auxiliary RAM holds for text page one. Those of a processor with a memory of its own, or its own order of
///   the machine's, as the Alto's Mesa has, are that processor's.
///  </para>
/// </remarks>
/// <param name="Name">The prefix that names it in memory references and expressions, such as <c>aux</c>.</param>
/// <param name="Label">What it is, such as "Auxiliary RAM".</param>
/// <param name="Areas">
///  The memory area that holds each of <paramref name="Ranges"/>, in order, as <see cref="IDebugMemory.ReadArea"/>
///  reports them; with <paramref name="AreaAt"/>, every area it gives.
/// </param>
/// <param name="Ranges">The CPU address ranges it holds bytes for.</param>
/// <param name="Peek">Reads a byte without side effects, or returns null where the bank has none.</param>
/// <param name="Poke">Writes a byte, returning false where the bank has none; null when it is read-only.</param>
/// <param name="InstructionSet">
///  The instruction set of the CPU the bank's addresses are for, when it is not the machine's own, such as the
///  SoftCard's Z80; null for the machine's CPU.
/// </param>
/// <param name="CanPoke">
///  Whether a write reaches an address now, for a bank whose writes can land on ROM or I/O, such as the SoftCard's
///  Z80 through its address translation; null when every byte it has can be written.
/// </param>
/// <param name="ReadsHere">
///  Whether the CPU reads the bank's byte at an address now, for a bank its areas do not tell apart from the CPU's
///  memory, such as an Apple III X-byte's view; null to go by the areas.
/// </param>
/// <param name="WritesHere">
///  Whether the CPU's write at an address changes the bank's byte now, for a bank whose writes go other than its reads,
///  such as the Apple III's RAM under its ROM, written unless write protection is on; null to go by
///  <paramref name="ReadsHere"/>, or by the areas.
/// </param>
/// <param name="ScopesAreas">
///  Whether only the modules naming the bank's areas describe it, as for a processor's own memory beside the machine's,
///  such as one of the Adam's 6801s; see <see cref="IAreaScopedMemory"/>.
/// </param>
/// <param name="PartAt">
///  The part of the bank an address is in, named by the switch that puts it in the CPU's view, such as the IIe's
///  alternate zero page and stack (ALTZP), for the memory map; null for a bank that is all one part.
/// </param>
/// <param name="AreaAt">
///  The area that holds an address within the ranges now, for a bank whose areas move with a memory map, such as the
///  128's Z80's, whose BIOS ROM is at <c>$0000-$0FFF</c> only in bank 0; null to go by the ranges' areas.
/// </param>
/// <param name="Reached">
///  The bank's address of the byte that an access reached, or null where it reached none of the bank's, given the CPU
///  address, whether it wrote, and whether a card's DMA made it: for a machine where an access can go elsewhere than the
///  memory map sends its address, as with the Apple III's extended addressing; null to go by the areas.
/// </param>
internal sealed record DebugMemoryBank(
    string Name,
    string Label,
    IReadOnlyList<Enum> Areas,
    IReadOnlyList<(ushort Start, int Length)> Ranges,
    Func<ushort, byte?> Peek,
    Func<ushort, byte, bool>? Poke,
    Retrocore.Isa.InstructionSet? InstructionSet = null,
    Func<ushort, bool>? CanPoke = null,
    Func<ushort, bool>? ReadsHere = null,
    Func<ushort, string?>? PartAt = null,
    Func<ushort, bool>? WritesHere = null,
    bool ScopesAreas = false,
    Func<ushort, Enum>? AreaAt = null,
    Func<ushort, bool, bool, ushort?>? Reached = null) : IAddressSpace
{
    /// <inheritdoc/>
    public int UnitBits => 8;

    /// <inheritdoc/>
    public int AddressBits => Wide?.AddressBits ?? 16;

    /// <summary>
    ///  Gets the highest address in the bank.
    /// </summary>
    internal uint AddressMask => uint.MaxValue >> (32 - AddressBits);

    /// <summary>
    ///  Gets the hexadecimal digits of an address: four for 16 bits.
    /// </summary>
    internal int AddressDigits => (AddressBits + 3) / 4;

    /// <summary>
    ///  Gets the bytes of a bank whose addresses are wider than 16 bits, which <see cref="Peek"/>,
    ///  <see cref="Poke"/> and <see cref="CanPoke"/> can't address; null for any other.
    /// </summary>
    public WideBankBytes? Wide { get; init; }

    /// <summary>
    ///  Gets whether no processor reads the bank at any address, only a chip through its registers, such as the RAM of a
    ///  Commodore RAM expansion unit: its addresses then say nothing of the CPU's.
    /// </summary>
    public bool IsOffTheBus { get; init; }

    /// <summary>
    ///  Gets the disassembly of a processor that writes its own instructions, or null for one whose
    ///  <see cref="InstructionSet"/> has their encodings.
    /// </summary>
    public IDebugDisassembly? Disassembly { get; init; }

    /// <summary>
    ///  Reads a byte without side effects, or returns null where the bank has none.
    /// </summary>
    /// <param name="address">The address, up to <see cref="AddressMask"/>.</param>
    /// <returns>The byte, or null.</returns>
    internal byte? PeekByte(uint address) => Wide is { } wide ? wide.Peek(address) : Peek((ushort)address);

    /// <summary>
    ///  Writes a byte.
    /// </summary>
    /// <param name="address">The address, up to <see cref="AddressMask"/>.</param>
    /// <param name="value">The byte.</param>
    /// <returns>False where the bank has no byte or is read-only.</returns>
    internal bool PokeByte(uint address, byte value) =>
        Wide is { } wide ? wide.Poke(address, value) : Poke?.Invoke((ushort)address, value) ?? false;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   None unless the bank names its own, as a processor's own memory beside the machine's does, such as one of the
    ///   Adam's 6801s; a bank of the machine's CPU addresses is described by the CPU's memory's regions.
    ///  </para>
    /// </remarks>
    public IReadOnlyList<DebugRegion> Regions { get; init; } = [];

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Only within <see cref="Ranges"/>, as some banks' readers index their storage from where the bank starts.
    ///  </para>
    /// </remarks>
    public uint? Read(uint address) => Holds(address) ? PeekByte(address) : null;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Only within <see cref="Ranges"/>, and only where <see cref="Writable"/> allows.
    ///  </para>
    /// </remarks>
    public bool Write(uint address, uint value) =>
        Holds(address)
            && value <= byte.MaxValue
            && Writable(address)
            && PokeByte(address, (byte)value);

    // Whether the bank has a byte at an address: within its ranges.
    private bool Holds(uint address) => address <= AddressMask && AreaOf(address) is not null;

    /// <summary>
    ///  Gets whether the CPU reads the bank's byte at an address now: where it reads one of the bank's areas, or, for
    ///  a bank that is a view of storage the areas do not tell apart, such as the Apple III's X-byte addressing,
    ///  where it reads the same byte.
    /// </summary>
    /// <param name="cpu">The CPU's memory.</param>
    /// <param name="address">The CPU address.</param>
    /// <returns>True when the CPU reads the bank's byte there.</returns>
    internal bool ReadBy(IDebugMemory cpu, uint address) =>
        ReadsHere?.Invoke((ushort)address) ?? Areas.Contains(cpu.ReadArea(address));

    /// <summary>
    ///  Gets whether another bank with the same areas can be at the bank's addresses, as with the halves of an Apple IIc's
    ///  ROM, so that <see cref="ReadsHere"/> says which one is.
    /// </summary>
    internal bool SharesAreas { get; init; }

    /// <summary>
    ///  Gets whether the bank is the one there now, of those that share an area the CPU reaches.
    /// </summary>
    /// <param name="address">The CPU address.</param>
    /// <returns>False when the bank <see cref="SharesAreas"/> and another one is there.</returns>
    internal bool IsMapped(uint address) => !SharesAreas || ReadsHere?.Invoke((ushort)address) != false;

    /// <summary>
    ///  Gets whether the CPU writes the bank's byte at an address now, which it can where it does not read it, such
    ///  as the IIe's auxiliary RAM with RAMWRT on and RAMRD off. A read-only bank is never written, and a bank whose
    ///  byte <see cref="ReadsHere"/> tells apart, such as an Apple III X-byte's view, is written where it is read, as
    ///  the CPU writes the RAM it reads.
    /// </summary>
    /// <param name="cpu">The CPU's memory.</param>
    /// <param name="address">The CPU address.</param>
    /// <returns>True when the CPU's writes there change the bank's byte.</returns>
    internal bool WrittenBy(IDebugMemory cpu, uint address) => Poke is not null
        && (WritesHere?.Invoke((ushort)address) ?? ReadsHere?.Invoke((ushort)address) ?? Areas.Contains(cpu.WriteArea(address)));

    /// <summary>
    ///  Gets whether a write reaches an address of the bank now.
    /// </summary>
    /// <param name="address">The CPU address.</param>
    /// <returns>True when the bank has a byte there that a write changes.</returns>
    internal bool Writable(uint address) => Wide is { } wide
        ? wide.CanPoke(address)
        : Poke is not null && Peek((ushort)address) is not null && (CanPoke?.Invoke((ushort)address) ?? true);

    /// <summary>
    ///  Gets the memory area that holds an address.
    /// </summary>
    /// <param name="address">The CPU address.</param>
    /// <returns>The area, or null when the bank has no byte there.</returns>
    internal Enum? AreaOf(uint address)
    {
        for (int index = 0; index < Ranges.Count; index++)
        {
            if (address >= Ranges[index].Start && address < Ranges[index].Start + Ranges[index].Length)
            {
                return AreaAt?.Invoke((ushort)address) ?? Areas[Math.Min(index, Areas.Count - 1)];
            }
        }

        return null;
    }
}
