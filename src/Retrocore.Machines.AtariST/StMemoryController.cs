// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Runtime.InteropServices;

namespace Retrocore.Machines.AtariST;

/// <summary>
///  The Atari ST's memory controller (the MMU): one or two banks of memory, the configuration that says how large they
///  are, and the addresses the video and the disk DMA read and write at.
/// </summary>
/// <remarks>
///  <para>
///   The configuration at <c>$FF8001</c> gives bank 0 in bits 3-2 and bank 1 in bits 1-0: 0 is 128 KB, 1 is 512 KB and
///   2 is 2 MB [1, section 9]. Bank 1 starts where bank 0 is set to end. A bank's chips take a word's address in two
///   halves, on 8 lines for 64K chips, 9 for 256K ones and 10 for 1M ones.
///  </para>
///  <para>
///   A bank set to another size than its chips' still gets the halves for the size it is set to, so chips with fewer
///   lines miss the top of both, and a pattern written repeats. That the low half is the address's low bits follows
///   from how the specification has the ROM find a bank's size: set to 2 MB, a bank of 128 KB repeats <c>$200</c> bytes
///   on, and one of 512 KB <c>$400</c> [1, section 2.2]. Chips with more lines than the size it is set to have the rest
///   low here, which no document says.
///  </para>
///  <para>
///   The STE's splits an address otherwise, so that a bank set too large repeats after its own size: TOS 1.06 finds the
///   sizes by what is 256 KB and 512 KB on, and no document describes it.
///  </para>
///  <para>
///   Memory's 4 MB always answers [2, the GLUE's and the memory controller's decodes]; without chips a read is taken as
///   an undriven bus's 1s.
///  </para>
///  <para>
///   The registers' unused bits read as 0: TOS 1.00 takes the DMA address's three bytes as a whole address to find when
///   a transfer has ended.
///  </para>
///  <para>
///   The video's address is loaded from its base, a multiple of 256, as the vertical sync ends, and steps a word at a
///   time [1, section 3.1].
///  </para>
///  <para>
///   The STE's lets a program write the video's address while it runs, gives its base a low byte at <c>$FF820D</c>, and
///   at <c>$FF820F</c> has the words to skip from the end of a line to the next [3]. A write to the base's other bytes
///   clears the low one, which the document doesn't say: programs for the ST, which don't know of it, need that.
///  </para>
///  <para>
///   References: [1] <em>Engineering Hardware Specification of the Atari ST Computer System</em> (Atari, 7 January
///   1986); [2] <em>520ST and 1040ST Service Manual</em> (Atari), "Main Memory", and schematic C070112 (Atari, 1985),
///   sheet 2; [3] <em>STE Developer Addendum</em> (Atari, 25 May 1989), "Video Modifications".
///  </para>
/// </remarks>
public sealed class StMemoryController
{
    /// <summary>
    ///  The space main memory has, in bytes.
    /// </summary>
    public const int AddressSpace = 0x40_0000;

    private const int Kilobytes512 = 0x8_0000;
    private const int Megabytes2 = 0x20_0000;

    // The word address lines a bank of 128 KB has in each half; each size up has another.
    private const int FewestLines = 8;
    private const ushort Undriven = 0xFFFF;
    private const uint AddressMask = 0x3F_FFFE;

    private readonly byte[] _ram;
    private readonly bool _isEnhanced;

    // The size code of each bank's chips, or -1 for a bank without any, and what the configuration sets them to.
    private readonly int _chips0;
    private readonly int _chips1;
    private byte _configuration;

    // Below this address the configuration agrees with the chips, so an address is its own place in memory.
    private uint _direct;

    /// <summary>
    ///  Creates the controller, its memory 0.
    /// </summary>
    /// <param name="ramSize">The size of memory: 512 KB, 1 MB, 2 MB or 4 MB.</param>
    /// <param name="isEnhanced">Whether it is the STE's.</param>
    /// <exception cref="ArgumentOutOfRangeException"><paramref name="ramSize"/> is another size.</exception>
    internal StMemoryController(int ramSize, bool isEnhanced = false)
    {
        _isEnhanced = isEnhanced;
        (_chips0, _chips1) = ramSize switch
        {
            Kilobytes512 => (1, -1),
            2 * Kilobytes512 => (1, 1),
            Megabytes2 => (2, -1),
            2 * Megabytes2 => (2, 2),
            _ => throw new ArgumentOutOfRangeException(nameof(ramSize))
        };

        _ram = new byte[ramSize];
        Configuration = 0;
    }

    /// <summary>
    ///  Gets main memory: bank 0's chips, then bank 1's.
    /// </summary>
    public Span<byte> Ram => _ram;

    /// <summary>
    ///  Gets the exclusive limit of the RAM addresses that map directly to the chips.
    /// </summary>
    internal uint DirectLimit => _direct;

    /// <summary>
    ///  Reads a word of RAM at an address known to be below <see cref="DirectLimit"/>.
    /// </summary>
    /// <param name="address">The byte address; bit 0 is not used.</param>
    /// <returns>The word.</returns>
    internal ushort ReadDirect(uint address) => BinaryPrimitives.ReadUInt16BigEndian(_ram.AsSpan((int)(address & AddressMask)));

    /// <summary>
    ///  Gets the configuration register, <c>$FF8001</c>.
    /// </summary>
    public byte Configuration
    {
        get => _configuration;
        internal set
        {
            _configuration = (byte)(value & 0x0F);
            _direct = Code(0) == _chips0 ? (uint)Size(_chips0) : 0;
            if (_direct != 0 && Code(1) == _chips1) { _direct = (uint)_ram.Length; }
        }
    }

    /// <summary>
    ///  Gets the address the video starts a frame at, <c>$FF8201</c> and <c>$FF8203</c>, and on the STE <c>$FF820D</c>.
    /// </summary>
    public uint VideoBase { get; private set; }

    /// <summary>
    ///  Gets the words the STE's video skips after each line, <c>$FF820F</c>.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Atari's addendum calls it the number of words less one in its list of registers. Its section on scrolling has
    ///   it as here: with 0, a line follows the last, as on the ST.
    ///  </para>
    /// </remarks>
    public byte LineOffset { get; private set; }

    /// <summary>
    ///  Gets the address of the next video fetch. The CPU reads an earlier address at <c>$FF8205</c> to <c>$FF8209</c>.
    /// </summary>
    public uint VideoAddress { get; private set; }

    /// <summary>
    ///  Gets the address the disk DMA reads or writes next, <c>$FF8609</c> to <c>$FF860D</c>.
    /// </summary>
    public uint DmaAddress { get; private set; }

    /// <summary>
    ///  Clears the address registers, as the reset line does. Memory keeps its contents, and its configuration stays.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The specification, section 2.2, has a reset clear the configuration too. Atari's TOS shows that it doesn't:
    ///   after its <c>RESET</c> instruction, and before it writes the configuration, it looks in memory at <c>$420</c>
    ///   for the number that says memory is valid, and takes the configuration from <c>$424</c>. As banks are mapped
    ///   here, those of 512 KB set to 128 KB have other bytes there, and a warm start would never find it.
    ///  </para>
    /// </remarks>
    internal void Reset()
    {
        VideoBase = 0;
        LineOffset = 0;
        VideoAddress = 0;
        DmaAddress = 0;
    }

    /// <summary>
    ///  Reads a word of memory.
    /// </summary>
    /// <param name="address">The address, in memory's 4 MB; bit 0 is not used.</param>
    /// <returns>The word, or <c>$FFFF</c> where there are no chips.</returns>
    public ushort Read(uint address)
    {
        int index = Index(address);
        return index < 0 ? Undriven : BinaryPrimitives.ReadUInt16BigEndian(_ram.AsSpan(index));
    }

    /// <summary>
    ///  Gets where in <see cref="Ram"/> the word at an address is.
    /// </summary>
    /// <param name="address">The address, in memory's 4 MB; bit 0 is not used.</param>
    /// <returns>The index of its high byte, or -1 where there are no chips.</returns>
    internal int Index(uint address)
    {
        address &= AddressMask;
        return address < _direct ? (int)address : IndexAsConfigured(address);
    }

    /// <summary>
    ///  Writes a word of memory.
    /// </summary>
    /// <param name="address">The address, in memory's 4 MB; bit 0 is not used.</param>
    /// <param name="value">The word.</param>
    internal void Write(uint address, ushort value)
    {
        int index = Index(address);
        if (index >= 0) { BinaryPrimitives.WriteUInt16BigEndian(_ram.AsSpan(index), value); }
    }

    /// <summary>
    ///  Loads the video's address from its base.
    /// </summary>
    internal void StartFrame() => VideoAddress = VideoBase;

    /// <summary>
    ///  Moves the video's address on from the end of a line to the next.
    /// </summary>
    internal void EndLine() => VideoAddress = (VideoAddress + (2u * LineOffset)) & AddressMask;

    /// <summary>
    ///  Reads the video's next word.
    /// </summary>
    /// <returns>The word.</returns>
    internal ushort FetchVideo()
    {
        ushort value = Read(VideoAddress);
        VideoAddress = (VideoAddress + 2) & AddressMask;
        return value;
    }

    /// <summary>
    ///  Gets whether sequential video fetches can hit a word, allowing for RAM aliases.
    /// </summary>
    /// <param name="address">The word's bus address.</param>
    /// <param name="words">The most sequential words that could be fetched.</param>
    /// <returns>Whether a fetch may use this word's memory.</returns>
    internal bool CouldFetch(uint address, ulong words) =>
        ((address - VideoAddress) & AddressMask) < 2 * words || _direct != _ram.Length;

    /// <summary>
    ///  Fetches sequential video words, as <see cref="FetchVideo()"/> does each.
    /// </summary>
    /// <param name="words">The words to fetch.</param>
    internal void FetchVideo(Span<ushort> words)
    {
        int bytes = 2 * words.Length;
        if (VideoAddress + bytes > _direct)
        {
            foreach (ref ushort word in words) { word = FetchVideo(); }
            return;
        }

        BinaryPrimitives.ReverseEndianness(
            MemoryMarshal.Cast<byte, ushort>(_ram.AsSpan((int)VideoAddress, bytes)),
            words);

        VideoAddress = (VideoAddress + (uint)bytes) & AddressMask;
    }

    /// <summary>
    ///  Reads the disk DMA's next word.
    /// </summary>
    /// <returns>The word.</returns>
    internal ushort FetchDma()
    {
        ushort value = Read(DmaAddress);
        DmaAddress = (DmaAddress + 2) & AddressMask;
        return value;
    }

    /// <summary>
    ///  Writes the disk DMA's next word.
    /// </summary>
    /// <param name="value">The word.</param>
    internal void StoreDma(ushort value)
    {
        Write(DmaAddress, value);
        DmaAddress = (DmaAddress + 2) & AddressMask;
    }

    /// <summary>
    ///  Reads one of the registers.
    /// </summary>
    /// <param name="offset">Its address, less <c>$FF8000</c>.</param>
    /// <returns>The value; a register's unused bits read as 0, and a register that isn't there as 1s.</returns>
    internal byte ReadRegister(int offset) => offset switch
    {
        0x001 => _configuration,
        0x201 => (byte)(VideoBase >> 16),
        0x203 => (byte)(VideoBase >> 8),
        0x20D when _isEnhanced => (byte)VideoBase,
        0x20F when _isEnhanced => LineOffset,
        0x609 => (byte)(DmaAddress >> 16),
        0x60B => (byte)(DmaAddress >> 8),
        0x60D => (byte)DmaAddress,
        _ => 0xFF
    };

    /// <summary>
    ///  Reads a byte of the video address, backing out advances that have not reached the CPU.
    /// </summary>
    /// <param name="offset">The register's address, less <c>$FF8000</c>.</param>
    /// <param name="recentBytes">Bytes fetched or skipped since the CPU-visible address.</param>
    /// <returns>The addressed byte of the counter.</returns>
    internal byte ReadVideoCounter(int offset, uint recentBytes) =>
        (byte)(((VideoAddress - recentBytes) & AddressMask) >> ((0x209 - offset) * 4));

    /// <summary>
    ///  Writes a byte of the STE's video address where the CPU sees it, so that the advances it has yet to see still come.
    /// </summary>
    /// <param name="offset">The register's address, less <c>$FF8000</c>.</param>
    /// <param name="value">The value.</param>
    /// <param name="recentBytes">Bytes fetched or skipped since the CPU-visible address.</param>
    internal void WriteVideoCounter(int offset, byte value, uint recentBytes)
    {
        int shift = (0x209 - offset) * 4;
        uint seen = ((VideoAddress - recentBytes) & ~(0xFFu << shift)) | ((uint)value << shift);
        VideoAddress = ((seen & ~1u) + recentBytes) & AddressMask;
    }

    /// <summary>
    ///  Writes one of the registers.
    /// </summary>
    /// <param name="offset">Its address, less <c>$FF8000</c>.</param>
    /// <param name="value">The value.</param>
    internal void WriteRegister(int offset, byte value)
    {
        switch (offset)
        {
            case 0x001:
                Configuration = value;
                break;
            case 0x201:
                VideoBase = (VideoBase & 0xFF00) | ((value & 0x3Fu) << 16);
                break;
            case 0x203:
                VideoBase = (VideoBase & 0x3F_0000) | ((uint)value << 8);
                break;
            case 0x20D when _isEnhanced:
                VideoBase = (VideoBase & 0x3F_FF00) | (value & 0xFEu);
                break;
            case 0x20F when _isEnhanced:
                LineOffset = value;
                break;
            case 0x609:
                DmaAddress = (DmaAddress & 0xFFFF) | ((value & 0x3Fu) << 16);
                break;
            case 0x60B:
                DmaAddress = (DmaAddress & 0x3F_00FF) | ((uint)value << 8);
                break;
            case 0x60D:
                DmaAddress = (DmaAddress & 0x3F_FF00) | (value & 0xFEu);
                break;
        }
    }

    private int IndexAsConfigured(uint address)
    {
        uint first = (uint)Size(Code(0));
        int bank = address < first ? 0 : 1;
        int chips = bank == 0 ? _chips0 : _chips1;
        uint within = bank == 0 ? address : address - first;
        if (chips < 0 || within >= Size(Code(bank))) { return -1; }

        int start = bank == 0 ? 0 : Size(_chips0);
        if (_isEnhanced) { return start + ((int)within & (Size(chips) - 2)); }

        // The halves the bank's size gives, of which its chips have only their own lines.
        int lines = FewestLines + Code(bank);
        int chipLines = FewestLines + chips;
        uint word = within >> 1;
        uint mask = (1u << chipLines) - 1;
        uint low = word & ((1u << lines) - 1) & mask;
        uint high = (word >> lines) & mask;
        return start + (int)(((high << chipLines) | low) << 1);
    }

    // A bank's size code as configured. The specification reserves 3, which is taken as 2 MB.
    private int Code(int bank) => Math.Min(2, bank == 0 ? _configuration >> 2 : _configuration & 3);

    private static int Size(int code) => 0x2_0000 << (2 * code);
}
