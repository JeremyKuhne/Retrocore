// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  A Texas Instruments TMS 6100 Voice Synthesis Memory: a 16K x 8 ROM read a bit at a time through its own address
///  counter, as a TMS 5220 reads its speech data.
/// </summary>
/// <remarks>
///  <para>
///   From the <i>TMS 6100 Voice Synthesis Data Manual</i> (1986): M1 pulses load the address a nibble at a time, the
///   least significant first, five nibbles in all: nibbles A to C and the low half of D are the 14-bit address, the
///   high half of D and the low half of E the 4-bit internal chip select, and the high half of E is ignored. Each M0
///   pulse puts the next bit on ADD8, the least significant bit first, and the address counter advances after a
///   byte's eight bits. The chip select is the counter's top four bits, so the chip answers only while the counter is
///   in its bank, and a run of reads carries into the next bank. M0 and M1 pulsed together (read and branch) load
///   the counter from the addressed byte and the next and start an access, with no dummy read needed; it is for a
///   chip used singly.
///  </para>
///  <para>
///   From the <i>TMS5220 Voice Synthesis Processor Data Manual</i>'s description of the VSM: each load puts its
///   nibble where the load pointer is and moves the pointer up a nibble; the first read after a load (the dummy read)
///   resets the pointer and starts the access, and transfers nothing; only the VSM that is selected drives its data,
///   as the 6100's manual says too; read and branch replaces the counter's 14 low-order bits, keeping the chip
///   select, and doesn't work with more than one VSM (bus contention). TI's US patent 4,209,836, on the speech ROM of
///   its embodiment, gives the byte order: the first byte read is the low eight bits of the new address and the next
///   the high six.
///  </para>
///  <para>
///   The model's reading of what the manuals leave open: loads after the fifth are ignored until a read or a read and
///   branch; a single load changes its nibble, though the VSP manual says a minimum of two loads are needed to change
///   the address; the second byte of a read and branch comes from the same chip (wrapping at its end), and a chip
///   that isn't selected leaves its counter as it is on a read and branch; the chip starts ready at address 0, as if
///   the power-up dummy load and read had been done; the one-bit (serial) output option is the one modeled, as the
///   TMS 5220 reads its data serially on ADD8. The VSP manual says the serial transfer starts "with the MSB" and the
///   6100's own manual "from LSB to MSB"; the model follows the 6100's. The external chip select and its exclusive-OR
///   option aren't modeled: the chip is always enabled by its external select.
///  </para>
/// </remarks>
public sealed class Tms6100
{
    /// <summary>
    ///  The bytes the chip holds.
    /// </summary>
    public const int Size = 0x4000;

    private const int Nibbles = 5;
    private const int CounterBits = 18;
    private const int CounterMask = (1 << CounterBits) - 1;
    private const int AddressBits = 14;

    private readonly byte[] _contents = new byte[Size];
    private int _counter;
    private int _nibble;
    private int _bit;
    private bool _accessPending;

    /// <summary>
    ///  Creates the chip.
    /// </summary>
    /// <param name="contents">Its contents, up to 16 KB; the rest reads as zeros.</param>
    /// <param name="bank">Its internal chip select, 0 to 15.</param>
    /// <exception cref="ArgumentException">The contents are over 16 KB.</exception>
    /// <exception cref="ArgumentOutOfRangeException">The bank isn't 0 to 15.</exception>
    public Tms6100(ReadOnlySpan<byte> contents, int bank)
    {
        if (contents.Length > Size)
        {
            throw new ArgumentException($"A TMS 6100 holds {Size} bytes, not {contents.Length}.", nameof(contents));
        }

        ArgumentOutOfRangeException.ThrowIfNegative(bank);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(bank, 15);
        contents.CopyTo(_contents);
        Bank = bank;
    }

    /// <summary>
    ///  Gets the chip's internal chip select, the bank it answers in.
    /// </summary>
    public int Bank { get; }

    /// <summary>
    ///  Gets the address counter: the 14-bit address and, above it, the 4-bit chip select.
    /// </summary>
    public int Counter => _counter;

    /// <summary>
    ///  Gets whether the counter is in the chip's bank, so that it drives its data.
    /// </summary>
    public bool IsSelected => _counter >> AddressBits == Bank;

    /// <summary>
    ///  An M1 pulse: loads the next nibble of the address.
    /// </summary>
    /// <param name="nibble">The nibble on ADD1-ADD8, ADD1 its least significant bit.</param>
    public void LoadAddress(int nibble)
    {
        if (_nibble < Nibbles)
        {
            int shift = 4 * _nibble;
            int loaded = ((nibble & 0xF) << shift) & CounterMask;
            _counter = (_counter & ~(0xF << shift) & CounterMask) | loaded;
            _nibble++;
        }

        _accessPending = true;
    }

    /// <summary>
    ///  An M0 pulse: the first after a load starts the access and gives nothing; each after it gives the next bit.
    /// </summary>
    /// <returns>The bit on ADD8, or null when the pulse starts an access or the chip isn't selected.</returns>
    public bool? Read()
    {
        _nibble = 0;
        if (_accessPending)
        {
            _accessPending = false;
            _bit = 0;
            return null;
        }

        bool? bit = IsSelected ? (_contents[_counter & (Size - 1)] >> _bit & 1) != 0 : null;
        if (++_bit == 8)
        {
            _bit = 0;
            _counter = (_counter + 1) & CounterMask;
        }

        return bit;
    }

    /// <summary>
    ///  M0 and M1 pulsed together: loads the address from the addressed byte and the next, and starts the access.
    /// </summary>
    public void ReadAndBranch()
    {
        if (IsSelected)
        {
            int first = _contents[_counter & (Size - 1)];
            int second = _contents[(_counter + 1) & (Size - 1)];
            int address = ((second << 8) | first) & ((1 << AddressBits) - 1);
            _counter = (_counter & ~((1 << AddressBits) - 1)) | address;
        }

        _nibble = 0;
        _bit = 0;
        _accessPending = false;
    }
}
