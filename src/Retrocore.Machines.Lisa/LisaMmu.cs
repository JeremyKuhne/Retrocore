// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Lisa;

/// <summary>
///  The Lisa's memory management unit: four contexts of 128 segments, each with an origin and a limit, that turn the
///  68000's 24-bit logical addresses into memory, I/O or special I/O addresses.
/// </summary>
/// <remarks>
///  <para>
///   A logical address's bits 17-23 pick the segment, bits 9-16 the page within it, and bits 0-8 the byte in the
///   page. The segment's origin register (SOR) holds the physical page it starts at, which the page is added to; its
///   limit register (SLR) holds four control bits (bits 8-11: the space, and whether it is read-only or a stack) and
///   the segment's length in pages, in two's complement. A stack segment is used from its top down, so its limit
///   is the ones' complement of the lowest page it may touch. An access that is past the limit, to an invalid
///   segment, or that writes a read-only one ends with a bus error.
///  </para>
///  <para>
///   Supervisor accesses use context 0, and user accesses the context the SEG1 and SEG2 latches select. In setup
///   mode, which reset enters, the MMU is bypassed: an address goes to special I/O as it is, unless its bit 14 is set,
///   which translates it through context 0, so a program in RAM can keep running while the registers are loaded.
///  </para>
///  <para>
///   Sources: the Lisa Hardware Reference Manual (May 1983) sections 2.3 and 4.4, and MAME's <c>lisammu.cpp</c>,
///   which supplies the control-bit codes the manual's scanned figure loses and the context-0 translation in setup
///   mode.
///  </para>
/// </remarks>
public sealed class LisaMmu
{
    /// <summary>
    ///  The number of contexts.
    /// </summary>
    public const int ContextCount = 4;

    /// <summary>
    ///  The number of segments in each context.
    /// </summary>
    public const int SegmentCount = 128;

    /// <summary>
    ///  The bits of the physical address: 2 MB.
    /// </summary>
    public const uint PhysicalMask = 0x1F_FFFF;

    private const int SegmentShift = 17;
    private const int PageShift = 9;
    private const uint OffsetMask = (1u << SegmentShift) - 1;
    private const uint SetupTranslateBit = 0x4000;
    private const ushort RegisterMask = 0x0FFF;

    private readonly ushort[] _origins = new ushort[ContextCount * SegmentCount];
    private readonly ushort[] _limits = new ushort[ContextCount * SegmentCount];
    private readonly uint[] _bases = new uint[ContextCount * SegmentCount];
    private readonly uint[] _bounds = new uint[ContextCount * SegmentCount];
    private readonly LisaSegmentKind[] _kinds = new LisaSegmentKind[ContextCount * SegmentCount];

    /// <summary>
    ///  Creates the MMU in setup mode, in context 0, with every segment invalid.
    /// </summary>
    public LisaMmu() => Reset();

    /// <summary>
    ///  Gets or sets the context user accesses use, 0-3: SEG1 is bit 0 and SEG2 bit 1. It also picks the context
    ///  whose registers special I/O reads and writes.
    /// </summary>
    /// <exception cref="ArgumentOutOfRangeException">The value is not 0-3.</exception>
    public int Context
    {
        get;
        set
        {
            ArgumentOutOfRangeException.ThrowIfGreaterThan((uint)value, (uint)(ContextCount - 1), nameof(value));
            field = value;
        }
    }

    /// <summary>
    ///  Gets or sets whether the MMU is in setup mode (the START bit), in which it is bypassed for addresses with bit
    ///  14 clear.
    /// </summary>
    public bool IsSetup { get; set; }

    /// <summary>
    ///  Enters setup mode in context 0. The registers keep their values: at power-on they are unknown, which the
    ///  first <see cref="LisaMmu()"/> makes invalid.
    /// </summary>
    public void Reset()
    {
        IsSetup = true;
        Context = 0;
    }

    /// <summary>
    ///  Translates a logical address.
    /// </summary>
    /// <param name="address">The 24-bit logical address.</param>
    /// <param name="supervisor">Whether the access is in supervisor mode, which uses context 0.</param>
    /// <param name="write">Whether the access writes.</param>
    /// <param name="physical">
    ///  Receives the address in the space returned: 21 bits for memory and I/O, and for special I/O the logical
    ///  address, which it decodes.
    /// </param>
    /// <returns>The space; <see cref="LisaSpace.None"/> for an access that ends in a bus error.</returns>
    public LisaSpace Translate(uint address, bool supervisor, bool write, out uint physical)
    {
        address &= 0xFF_FFFF;
        int segment = (int)(address >> SegmentShift);
        int slot;
        if (IsSetup)
        {
            if ((address & SetupTranslateBit) == 0)
            {
                physical = address;
                return LisaSpace.SpecialIo;
            }

            slot = segment;
        }
        else
        {
            slot = supervisor ? segment : (Context << 7) | segment;
        }

        uint mapped = _bases[slot] + (address & OffsetMask);
        bool below = mapped < _bounds[slot];
        LisaSpace space = _kinds[slot] switch
        {
            LisaSegmentKind.ReadWrite when below => LisaSpace.Memory,
            LisaSegmentKind.ReadOnly when below && !write => LisaSpace.Memory,
            LisaSegmentKind.ReadWriteStack when !below => LisaSpace.Memory,
            LisaSegmentKind.ReadOnlyStack when !below && !write => LisaSpace.Memory,
            LisaSegmentKind.Io when below => LisaSpace.Io,
            LisaSegmentKind.SpecialIo when below => LisaSpace.SpecialIo,
            _ => LisaSpace.None
        };

        // Special I/O decodes the logical address, as the manual's sections 2.4 and 4.4 have it. MAME decodes the
        // origin plus the offset wherever it translates, which agrees on bits 14-16 for an origin of 0 but takes a
        // register's segment from the origin. Memory and I/O see the 21 bits the board drives.
        physical = space == LisaSpace.SpecialIo ? address : mapped & PhysicalMask;
        return space;
    }

    /// <summary>
    ///  Reads a segment's origin register in the current context.
    /// </summary>
    /// <param name="segment">The segment, 0-127.</param>
    /// <returns>The register's 12 bits.</returns>
    public ushort ReadOrigin(int segment) => _origins[Slot(segment)];

    /// <summary>
    ///  Reads a segment's limit register in the current context.
    /// </summary>
    /// <param name="segment">The segment, 0-127.</param>
    /// <returns>The register's 12 bits.</returns>
    public ushort ReadLimit(int segment) => _limits[Slot(segment)];

    /// <summary>
    ///  Writes a segment's origin register in the current context.
    /// </summary>
    /// <param name="segment">The segment, 0-127.</param>
    /// <param name="value">The value; bits above 11 are not stored.</param>
    public void WriteOrigin(int segment, ushort value)
    {
        int slot = Slot(segment);
        _origins[slot] = (ushort)(value & RegisterMask);
        Recompute(slot);
    }

    /// <summary>
    ///  Writes a segment's limit register in the current context.
    /// </summary>
    /// <param name="segment">The segment, 0-127.</param>
    /// <param name="value">The value; bits above 11 are not stored.</param>
    public void WriteLimit(int segment, ushort value)
    {
        int slot = Slot(segment);
        _limits[slot] = (ushort)(value & RegisterMask);
        Recompute(slot);
    }

    private int Slot(int segment)
    {
        ArgumentOutOfRangeException.ThrowIfGreaterThan((uint)segment, (uint)(SegmentCount - 1), nameof(segment));
        return (Context << 7) | segment;
    }

    private void Recompute(int slot)
    {
        uint origin = (uint)_origins[slot] << PageShift;
        int limit = _limits[slot];
        LisaSegmentKind kind = (limit >> 8) switch
        {
            4 => LisaSegmentKind.ReadOnlyStack,
            5 => LisaSegmentKind.ReadOnly,
            6 => LisaSegmentKind.ReadWriteStack,
            7 => LisaSegmentKind.ReadWrite,
            9 => LisaSegmentKind.Io,
            15 => LisaSegmentKind.SpecialIo,
            _ => LisaSegmentKind.Invalid
        };

        // The length is in two's complement: a limit of 0 is all 256 pages and $FF one page. A stack's limit is the
        // ones' complement of the lowest page it may use, so $FF is all 256 and 0 one page, the top one.
        int pages = limit & 0xFF;
        bool stack = kind is LisaSegmentKind.ReadOnlyStack or LisaSegmentKind.ReadWriteStack;
        _bases[slot] = origin;
        _bounds[slot] = origin + ((uint)((stack ? 0xFF : 0x100) - pages) << PageShift);
        _kinds[slot] = kind;
    }
}
