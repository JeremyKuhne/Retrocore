// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  A Texas Instruments TMC0430 GROM (Graphics Read Only Memory): 6,144 bytes of read-only memory reached through
///  an 8-bit interface with its own auto-incrementing address counter.
/// </summary>
/// <remarks>
///  <para>
///   TI's documents describe the chip only from the outside; its own specification has not been found. What they say: a
///   GROM holds 6,144 bytes and has an on-board 13-bit program counter that is written and read through an 8-bit
///   interface and increments by itself (<i>TI-99/4A Console and Peripheral Expansion System Technical Data</i>,
///   glossary). An address is written high byte first; data is then read from the read data address; the address reads
///   back high byte first and must be decremented by one, and reading it leaves the address indeterminate
///   (<i>Editor/Assembler</i> §16.5). No data can be written to a GROM, only to a GRAM (§16.5.4). The address advances
///   after each read or write (<i>Peripheral Expansion System Theory of Operation</i> §1.2.1; <i>GPL Programmer's
///   Guide</i>, Appendix L). GROM n holds addresses n × <c>&gt;2000</c> to n × <c>&gt;2000</c> + <c>&gt;17FF</c>, up to
///   eight GROMs (<i>Editor/Assembler</i> §24.2.1.3). The cartridge port gives a GROM its select (GS), M0 on A14 and M1
///   on DBIN (console I/O pin assignments); the P-Code card's eight GROMs are connected in parallel, with A14 choosing
///   data or address and DBIN read or write (<i>Peripheral Expansion System Theory of Operation</i> §7.3). The
///   console's addresses (<c>&gt;9800</c> read data, <c>&gt;9802</c> read address, <c>&gt;9C00</c> write data,
///   <c>&gt;9C02</c> write address, §16.5) put A14, and so M0, high for the address; M1 follows DBIN, high for a read.
///  </para>
///  <para>
///   The rest is this model's reading of those facts, to be checked when phase 0 can run the console's ROMs:
///  </para>
///  <list type="bullet">
///   <item>
///    <description>
///     The console's and a cartridge's GROMs are wired in parallel too: every GROM sees every access and keeps the
///     whole 16-bit address; the top three bits name the GROM, and the 13-bit counter is the low thirteen, so an
///     increment wraps within the GROM's 8 KB space.
///    </description>
///   </item>
///   <item>
///    <description>
///     The chip reads ahead: after an address write, a data read or a data write it fetches the byte at the address
///     and advances. A data read returns the byte fetched before, which is why the address read back is one more
///     than the next byte's. A data write leaves a GROM's bytes as they are.
///    </description>
///   </item>
///   <item>
///    <description>
///     The address shifts a byte at a time: an address write makes the address the byte last written to the
///     address before it, as the high byte, and this one, so two writes set it whatever came first; a read gives
///     the high byte and shifts the low byte up, so two reads give the address and leave it changed, which
///     <i>Editor/Assembler</i> §16.5 calls indeterminate.
///    </description>
///   </item>
///   <item>
///    <description>
///     Only the GROM the address names drives a data read, and none drives one for the 2 KB above a GROM's 6 KB,
///     which phase 0 asks about. Every GROM drives an address read, all with the same value.
///    </description>
///   </item>
///   <item>
///    <description>
///     The GROM READY timing is not modeled: accesses take effect at once.
///    </description>
///   </item>
///  </list>
/// </remarks>
public sealed class Tmc0430
{
    /// <summary>
    ///  The bytes a GROM holds.
    /// </summary>
    public const int Size = 6144;

    /// <summary>
    ///  The bytes of address space each GROM takes: GROM n starts at n times this.
    /// </summary>
    public const int Space = 0x2000;

    private const int CounterMask = Space - 1;

    private readonly byte[] _contents;
    private readonly int _number;
    private ushort _address;
    private byte _lastWritten;
    private byte _prefetched;
    private bool _prefetchedHere;

    /// <summary>
    ///  Creates a GROM.
    /// </summary>
    /// <param name="number">The GROM's number, 0 to 7, which picks the 8 KB of the address space it answers.</param>
    /// <param name="contents">
    ///  Its contents, at most <paramref name="size"/> bytes from the start of its space; any bytes not given read as 0.
    /// </param>
    /// <param name="size">
    ///  The bytes it holds: <see cref="Size"/>, or up to <see cref="Space"/> for a circuit that emulates a GROM and
    ///  fills its space.
    /// </param>
    /// <exception cref="ArgumentOutOfRangeException">
    ///  <paramref name="number"/> is not 0 to 7, <paramref name="size"/> is over <see cref="Space"/>, or
    ///  <paramref name="contents"/> is longer than <paramref name="size"/>.
    /// </exception>
    public Tmc0430(int number, ReadOnlySpan<byte> contents, int size = Size)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(number);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(number, 7);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(size, Space);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(contents.Length, size, nameof(contents));
        _number = number;
        _contents = new byte[size];
        contents.CopyTo(_contents);
    }

    /// <summary>
    ///  Gets the GROM's number, 0 to 7.
    /// </summary>
    public int Number => _number;

    /// <summary>
    ///  Gets the GROM's contents, all the bytes it holds, for a debugger; reading them moves nothing.
    /// </summary>
    public ReadOnlySpan<byte> Contents => _contents;

    /// <summary>
    ///  Gets the address of the next byte a fetch reads; after an address write or a data access it is one more than
    ///  the address of the byte the next data read returns.
    /// </summary>
    public ushort Address => _address;

    /// <summary>
    ///  Writes one byte of the address (M0 high, M1 low; the console's <c>&gt;9C02</c>): the address becomes the byte
    ///  last written to the address before this one, as its high byte, and this one; then the GROM fetches the byte
    ///  there and advances.
    /// </summary>
    /// <param name="value">The byte.</param>
    public void WriteAddress(byte value)
    {
        _address = (ushort)((_lastWritten << 8) | value);
        _lastWritten = value;
        Fetch();
    }

    /// <summary>
    ///  Reads one byte of the address (M0 high, M1 high; <c>&gt;9802</c>): the high byte, shifting the low byte up.
    /// </summary>
    /// <returns>The address's high byte.</returns>
    public byte ReadAddress()
    {
        byte high = (byte)(_address >> 8);
        _address = (ushort)(_address << 8);
        return high;
    }

    /// <summary>
    ///  Reads data (M0 low, M1 high; <c>&gt;9800</c>): the byte fetched before, then the GROM fetches the next one and
    ///  advances.
    /// </summary>
    /// <returns>
    ///  The byte, or <see langword="null"/> when this GROM does not drive it: the byte's address is another GROM's or
    ///  above the bytes this one holds.
    /// </returns>
    public byte? ReadData()
    {
        byte? value = _prefetchedHere ? _prefetched : null;
        Fetch();
        return value;
    }

    /// <summary>
    ///  Writes data (M0 low, M1 low; <c>&gt;9C00</c>): a GROM keeps nothing, but the address still advances.
    /// </summary>
    /// <param name="value">The byte, which a GROM ignores.</param>
    public void WriteData(byte value)
    {
        _ = value;
        Fetch();
    }

    private void Fetch()
    {
        int offset = _address & CounterMask;
        _prefetchedHere = _address >> 13 == _number && offset < _contents.Length;
        _prefetched = _prefetchedHere ? _contents[offset] : (byte)0;
        _address = (ushort)((_address & ~CounterMask) | ((_address + 1) & CounterMask));
    }
}
