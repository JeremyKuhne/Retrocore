// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6502;
using Retrocore.Isa;

namespace Retrocore.Assembler;

/// <summary>
///  An editable single-image analysis project. Reanalysis never overwrites caller annotations.
/// </summary>
/// <remarks>
///  Image bytes are in sequential CPU order, wrapping within the program bank on a set with a narrower PC
///  than its address bus. An image represents at most one bank on such a set. Analysis uses explicit CPU mode
///  hints at their exact addresses; it does not infer mode. An instruction of unknown width is preserved as data.
/// </remarks>
public sealed class AnalysisProject
{
    private Dictionary<uint, IsaDecodeState>? _decodeModes;

    /// <summary>
    ///  Creates a project with an owned image and an initial entry point at its origin.
    /// </summary>
    /// <param name="image">The input bytes, copied into project-owned storage.</param>
    /// <param name="origin">The non-wrapping load address.</param>
    /// <param name="variant">The CPU encoding set.</param>
    public AnalysisProject(ReadOnlySpan<byte> image, int origin, ProcessorVariant variant)
        : this(image, origin, Enum.IsDefined(variant) ? M6502Isa.Get(variant) : throw new ArgumentOutOfRangeException(nameof(variant)))
    {
    }

    /// <summary>
    ///  Creates a project for any CPU's instruction set, with the origin as its only entry point.
    /// </summary>
    /// <param name="image">The bytes to analyze, copied.</param>
    /// <param name="origin">The address of the first byte.</param>
    /// <param name="set">
    ///  The CPU's instruction set, such as one from <see cref="CpuCatalog"/>, with at most 24 address bits.
    /// </param>
    /// <exception cref="ArgumentException">The set's addresses are wider than 24 bits.</exception>
    /// <exception cref="ArgumentOutOfRangeException">
    ///  The image does not fit in the address space or program bank.
    /// </exception>
    public AnalysisProject(ReadOnlySpan<byte> image, int origin, Retrocore.Isa.InstructionSet set)
    {
        ArgumentNullException.ThrowIfNull(set);
        if (set.AddressBits > InstructionEncoding.MaximumAddressBits)
        {
            // Analysis models address spaces up to the 68000's 24 bits.
            throw new ArgumentException(
                $"Analysis supports address spaces of up to {InstructionEncoding.MaximumAddressBits} bits, not {set.Name}'s.",
                nameof(set));
        }

        if (image.IsEmpty) { throw new ArgumentException("An analysis image cannot be empty.", nameof(image)); }
        int space = 1 << set.AddressBits;
        ArgumentOutOfRangeException.ThrowIfNegative(origin);
        ArgumentOutOfRangeException.ThrowIfGreaterThanOrEqual(origin, space);
        int bankSize = AssemblyAddressRange.BankSize(set);
        if (image.Length > AssemblyAddressRange.Capacity(origin, space, bankSize))
        {
            throw new ArgumentOutOfRangeException(nameof(image));
        }

        Image = image.ToArray();
        Origin = (uint)origin;
        InstructionSet = set;
        ImageMap = new(origin, image.Length, bankSize);
        EntryPoints.Add(Origin);
    }

    /// <summary>
    ///  Gets the mapping from file offsets to CPU addresses.
    /// </summary>
    internal AnalysisImageMap ImageMap { get; }

    /// <summary>
    ///  Gets or sets exact instruction pins, which can own bytes across the PC seam.
    /// </summary>
    internal List<uint>? PinnedInstructions { get; set; }

    /// <summary>
    ///  Gets the mode bits supplied for individual instruction starts in a mode-dependent instruction set.
    /// </summary>
    /// <remarks>
    ///  A hint is not an entry point and applies only at its mapped code address. Unspecified bits remain unknown.
    /// </remarks>
    public IDictionary<uint, IsaDecodeState> DecodeModes => _decodeModes ??= [];

    /// <summary>
    ///  Gets or sets whether W65C816 flow analysis infers mode changes along statically known paths.
    /// </summary>
    /// <remarks>
    ///  By default only exact <see cref="DecodeModes"/> hints are used. Inferred widths must agree on every
    ///  modeled incoming path, and unresolved transfers leave the hints-only behavior in place.
    /// </remarks>
    public bool InferDecodeModes { get; set; }

    /// <summary>
    ///  Gets the configured hints without allocating a collection for a project that has none.
    /// </summary>
    internal IReadOnlyDictionary<uint, IsaDecodeState>? DecodeModeHints => _decodeModes;

    /// <summary>
    ///  Gets the owned bytes; callers must not mutate their backing storage.
    /// </summary>
    public ReadOnlyMemory<byte> Image { get; }

    /// <summary>
    ///  Gets the first address.
    /// </summary>
    public uint Origin { get; }

    /// <summary>
    ///  Gets the CPU encoding set.
    /// </summary>
    public ProcessorVariant Variant => M6502Isa.VariantOf(InstructionSet);

    /// <summary>
    ///  Gets the CPU's instruction set.
    /// </summary>
    public Retrocore.Isa.InstructionSet InstructionSet { get; }

    /// <summary>
    ///  Gets or sets the analysis strategy.
    /// </summary>
    public DisassemblyMode Mode { get; set; } = DisassemblyMode.Flow;

    /// <summary>
    ///  Gets or sets whether flow tracing stops at a software interrupt. When false, tracing resumes after it;
    ///  a 6502 BRK also skips its signature byte.
    /// </summary>
    public bool StopOnBreak { get; set; } = true;

    /// <summary>
    ///  Gets or sets whether reference targets receive generated labels.
    /// </summary>
    public bool GenerateLabels { get; set; } = true;

    /// <summary>
    ///  Gets or sets whether flow analysis follows code addresses stored in the image.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   When true, declared CPU vectors and statically located indirect jump pointers become data and their
    ///   targets become entry points, provided every byte is in the image and none is reserved as code.
    ///   Banked pointer bytes are fetched in the pointer's bank. An NMOS <c>JMP (abs)</c> instead wraps its
    ///   fetch within a page. Fixed entry points need no pointer read.
    ///  </para>
    /// </remarks>
    public bool FollowVectors { get; set; } = true;

    /// <summary>
    ///  Gets or sets whether following vectors starts from the CPU's own: its NMI, RESET and IRQ vectors and its
    ///  fixed entry points, such as the Z80's restarts.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   False analyzes memory the CPU does not run as it stands, such as a bank of RAM that holds the addresses
    ///   of its vectors, while still following the pointers of its indirect jumps when <see cref="FollowVectors"/>
    ///   is true.
    ///  </para>
    /// </remarks>
    public bool CpuVectors { get; set; } = true;

    /// <summary>
    ///  Gets subroutine hints by entry address, including subroutines outside the image.
    /// </summary>
    public IDictionary<uint, AnalysisCall> Calls { get; } = new Dictionary<uint, AnalysisCall>();

    /// <summary>
    ///  Gets editable flow entry points; clear the initial entry when the image starts with data.
    /// </summary>
    public IList<uint> EntryPoints { get; } = [];

    /// <summary>
    ///  Gets explicit code/data ranges. Each pin describes linear CPU addresses, and explicit code is
    ///  decoded linearly within its range before tracing inferred code.
    /// </summary>
    public IList<AnalysisRegion> Regions { get; } = [];

    /// <summary>
    ///  Gets user symbols by address, including external addresses outside the image.
    /// </summary>
    public IDictionary<uint, string> Symbols { get; } = new Dictionary<uint, string>();

    /// <summary>
    ///  Gets address-attached comments, which may contain multiple physical lines.
    /// </summary>
    public IDictionary<uint, string> Comments { get; } = new Dictionary<uint, string>();
}
