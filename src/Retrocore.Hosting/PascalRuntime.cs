// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Pascal;
using System.Globalization;

namespace Retrocore.Hosting;

/// <summary>
///  UCSD Pascal's p-machine on a machine, once its interpreter is in memory: its registers at each fetch of a p-code,
///  the procedures running and their names. It is a debug level (see <see cref="ILanguageRuntime"/>): the p-machine's
///  registers are its own, shown as a thread of their own.
/// </summary>
/// <param name="host">The processor the interpreter runs on.</param>
/// <param name="name">The interpreter's name, such as <c>Apple III Pascal</c>.</param>
/// <param name="memory">The memory the interpreter sees.</param>
internal abstract class PascalRuntime(IDebugProcessor host, string name, IPascalMemory memory) : ILanguageRuntime
{
    private IAddressSpace[]? _reads;

    /// <inheritdoc/>
    public string Language => "pascal";

    /// <summary>
    ///  Gets what the interpreter is, such as <c>Apple III Pascal</c>.
    /// </summary>
    public string Name { get; } = name;

    /// <inheritdoc/>
    public IDebugProcessor Host { get; } = host;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The host's memory; <see cref="Memory"/> reads as the interpreter does, past the banks the CPU has switched
    ///   in now.
    ///  </para>
    /// </remarks>
    public IReadOnlyList<IAddressSpace> Reads => _reads ??= [Host.Memory];

    /// <inheritdoc/>
    public abstract bool Active { get; }

    /// <summary>
    ///  Gets the memory the interpreter sees.
    /// </summary>
    internal IPascalMemory Memory { get; } = memory;

    /// <summary>
    ///  Gets the running procedure's mark stack control word at the last fetch, or null before one.
    /// </summary>
    internal abstract PascalPointer? Mark { get; }

    /// <summary>
    ///  Gets the registers at the last fetch by name, or none before one.
    /// </summary>
    internal abstract IReadOnlyList<(string Name, PascalPointer Pointer)> NamedRegisters { get; }

    /// <summary>
    ///  Gets whether a segment has one number wherever it is called from, so a breakpoint can name it by that.
    /// </summary>
    internal virtual bool NumbersSegments => true;

    /// <summary>
    ///  Finds a segment's number in a listing.
    /// </summary>
    /// <param name="listing">The listing.</param>
    /// <param name="frame">A frame whose procedure is in the segment.</param>
    /// <param name="name">The segment's name.</param>
    /// <returns>The number, or null when the listing doesn't compile it.</returns>
    internal int? SegmentIn(PascalListing listing, PascalFrame frame, string name)
    {
        if (!ReadsListing(listing)) { return null; }
        if (!NumbersSegments) { return listing.NumberOf(name); }
        return listing.Compiles(frame.SegmentNumber, name) ? frame.SegmentNumber : null;
    }

    /// <summary>
    ///  Says whether a listing is of this p-machine's code: version IV.0 of the p-System has its own Compiler.
    /// </summary>
    /// <param name="listing">The listing.</param>
    /// <returns>Whether it is.</returns>
    internal bool ReadsListing(PascalListing listing) => listing.IsPSystem != NumbersSegments;

    /// <summary>
    ///  Looks for the interpreter, if it has not been found where it still is, and lets it go once it is gone.
    /// </summary>
    /// <returns>Whether the interpreter is known.</returns>
    internal abstract bool Scan();

    /// <summary>
    ///  Forgets the registers, which a reset makes stale until the next fetch.
    /// </summary>
    internal abstract void Reset();

    /// <summary>
    ///  Says whether an instruction is the interpreter's fetch of the next p-code.
    /// </summary>
    /// <param name="pc">The instruction's address.</param>
    /// <returns>True at the fetch.</returns>
    internal abstract bool AtFetch(ushort pc);

    /// <summary>
    ///  Notes the registers at a fetch.
    /// </summary>
    /// <returns>The procedure about to run a p-code, or null when the registers do not make sense.</returns>
    internal abstract PascalFrame? ObserveFetch();

    /// <summary>
    ///  Reads the procedures running at the last fetch.
    /// </summary>
    /// <returns>The frames, the running procedure first.</returns>
    internal abstract IReadOnlyList<PascalFrame> Frames();

    /// <summary>
    ///  Finds the frame whose locals are a frame's globals.
    /// </summary>
    /// <param name="frame">The frame.</param>
    /// <param name="frames">The procedures running, as <see cref="Frames"/> gives them.</param>
    /// <returns>The frame, or null when it isn't known.</returns>
    internal abstract PascalFrame? Globals(PascalFrame frame, IReadOnlyList<PascalFrame> frames);

    /// <summary>
    ///  Names the segment a frame's procedure is in.
    /// </summary>
    /// <param name="frame">The frame.</param>
    /// <returns>The name, or null when nothing names it.</returns>
    internal abstract string? SegmentName(PascalFrame frame);

    /// <summary>
    ///  Names a frame's procedure, such as <c>HELLO.2</c>, or by number, <c>1.2</c>, when nothing names its segment.
    /// </summary>
    /// <param name="frame">The frame.</param>
    /// <returns>The name.</returns>
    internal string Describe(PascalFrame frame)
    {
        string segment = SegmentName(frame) ?? frame.SegmentNumber.ToString(CultureInfo.InvariantCulture);
        return $"{segment}.{frame.Procedure}";
    }

    /// <summary>
    ///  Decodes the p-code at a frame's IPC.
    /// </summary>
    /// <param name="frame">The frame.</param>
    /// <returns>The instruction as text, or null when it does not decode.</returns>
    internal abstract string? Instruction(PascalFrame frame);

    /// <summary>
    ///  Reads a word as the interpreter does.
    /// </summary>
    /// <param name="pointer">Where it is.</param>
    /// <returns>The word.</returns>
    internal virtual ushort Word(PascalPointer pointer) => PascalMachine.Word(Memory, pointer);

    /// <summary>
    ///  Finds the bank of the machine's memory a pointer is into.
    /// </summary>
    /// <param name="pointer">The pointer.</param>
    /// <param name="bank">The bank's name, or null for memory as the CPU maps it.</param>
    /// <returns>Whether the debugger's memory view can show it, given that bank.</returns>
    internal abstract bool TryGetBank(PascalPointer pointer, out string? bank);

    /// <summary>
    ///  Formats a pointer.
    /// </summary>
    /// <param name="pointer">The pointer.</param>
    /// <returns>The text, such as <c>$1234</c>.</returns>
    internal virtual string Format(PascalPointer pointer) => pointer.ToString();

    /// <summary>
    ///  Finds where a statement's code starts: the first p-code from where the compiler was when it read the line,
    ///  which can be inside a p-code it had not finished.
    /// </summary>
    /// <param name="name">The name of the statement's segment.</param>
    /// <param name="statement">The statement's line in the listing.</param>
    /// <returns>
    ///  The offset from the procedure's entry; the listing's, when the code file is not on a disk in a drive.
    /// </returns>
    internal abstract int FirstPcode(string name, PascalListingLine statement);

    /// <summary>
    ///  Gets a count of the times the disks have been read, which changes when their code files and listings may have.
    /// </summary>
    internal virtual int Generation => 0;

    /// <summary>
    ///  Reads the disks in the drives again if one has changed since they were read.
    /// </summary>
    /// <returns>Whether they were read again.</returns>
    internal virtual bool Refresh() => false;

    /// <summary>
    ///  Gets the compiler listings on the disks in the drives, by file name, such as <c>/PASCAL2/HELLO.LST.TEXT</c>.
    /// </summary>
    internal virtual IReadOnlyList<(string File, PascalListing Listing)> Listings => [];
}
