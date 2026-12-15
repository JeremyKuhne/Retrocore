// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu;

/// <summary>
///  Describes a completed CPU clock cycle without allocating a trace object.
/// </summary>
/// <remarks>
///  <para>
///   It stays 16 bytes, so traces that keep one per cycle stay dense: cycle flags and W65C816S pins
///   share a byte.
///  </para>
///  <para>
///   Use <see cref="Operation"/> to identify a memory or I/O access. A W65C816S internal cycle may drive an
///   address and RWB even though neither VDA nor VPA qualifies the address. It reports
///   <see cref="BusOperation.None"/>, with the raw address and pins retained for tracing.
///  </para>
/// </remarks>
public readonly struct ProcessorCycle
{
    private const byte OpcodeFetchFlag = 1;
    private const byte StalledFlag = 2;
    // The W65C816S has a byte data bus, so its first qualifier shares the word flag's bit.
    private const byte WordFlag = 4;
    private const int W65C816AccessShift = 2;
    private const byte W65C816RwbLowFlag = 1 << 6;
    private const byte W65C816PinsFlag = 1 << 7;
    private const uint W65C816MaxAddress = 0xFF_FFFF;
    private const byte W65C816AccessBits =
        (byte)(W65C816BusAccess.OpcodeFetch | W65C816BusAccess.VectorPull | W65C816BusAccess.MemoryLock);

    /// <summary>
    ///  Records a W65C816S clock with driven address and RWB outputs. Only a qualified, non-stalled clock
    ///  reports a memory operation.
    /// </summary>
    /// <param name="number">The one-based clock number.</param>
    /// <param name="address">The raw 24-bit address, even when it is not qualified.</param>
    /// <param name="value">The data bus value, if known. It does not imply a memory transfer.</param>
    /// <param name="access">The asserted VDA, VPA, VPB and MLB signals.</param>
    /// <param name="rwbLow">Whether RWB is low (the write level).</param>
    /// <param name="isStalled">Whether this clock held the CPU without completing the access.</param>
    /// <exception cref="ArgumentOutOfRangeException">
    ///  The address exceeds 24 bits or <paramref name="access"/> contains an unknown flag.
    /// </exception>
    public ProcessorCycle(
        ulong number, uint address, byte value, W65C816BusAccess access, bool rwbLow, bool isStalled = false)
    {
        ArgumentOutOfRangeException.ThrowIfGreaterThan(address, W65C816MaxAddress);
        ArgumentOutOfRangeException.ThrowIfGreaterThan((byte)access, W65C816AccessBits, nameof(access));

        Number = number;
        _address = address;
        _value = value;

        int pins = W65C816PinsFlag | ((byte)access << W65C816AccessShift) | (rwbLow ? W65C816RwbLowFlag : 0);
        _flags = (byte)(pins | (isStalled ? StalledFlag : 0));
    }

    /// <summary>
    ///  Gets the one-based cycle number since construction or state restoration.
    /// </summary>
    public ulong Number { get; init; }

    // Keep these fields in order after Number so the entire trace fits in 16 bytes.
    private readonly uint _address;
    private readonly ushort _value;
    private readonly BusOperation _operation;
    private readonly byte _flags;

    /// <summary>
    ///  Gets the reported bus address. It can be a raw pin value rather than a memory location, as on an
    ///  unqualified W65C816S cycle or a Z80 refresh.
    /// </summary>
    /// <exception cref="ArgumentOutOfRangeException">A W65C816S address exceeds 24 bits.</exception>
    public uint Address
    {
        get => _address;
        init
        {
            if (HasW65C816Pins)
            {
                ArgumentOutOfRangeException.ThrowIfGreaterThan(value, W65C816MaxAddress);
            }

            _address = value;
        }
    }

    /// <summary>
    ///  Gets the reported data bus value. Use <see cref="Operation"/> to tell whether a transfer took place.
    /// </summary>
    /// <exception cref="ArgumentOutOfRangeException">A W65C816S value exceeds one byte.</exception>
    public ushort Value
    {
        get => _value;
        init
        {
            if (HasW65C816Pins)
            {
                ArgumentOutOfRangeException.ThrowIfGreaterThan(value, (ushort)byte.MaxValue);
            }

            _value = value;
        }
    }

    /// <summary>
    ///  Gets the bus operation. W65C816S pin levels and stall state determine this instead of the initializer.
    /// </summary>
    public BusOperation Operation
    {
        get
        {
            if (!HasW65C816Pins) { return _operation; }
            if (IsStalled || W65C816Qualifier == W65C816BusAccess.None) { return BusOperation.None; }
            return IsW65C816RwbLow ? BusOperation.Write : BusOperation.Read;
        }
        init
        {
            if (!HasW65C816Pins) { _operation = value; }
        }
    }

    /// <summary>
    ///  Gets whether this read fetched an instruction opcode. W65C816S pin levels and stall state determine this
    ///  instead of the initializer.
    /// </summary>
    public bool IsOpcodeFetch
    {
        get => HasW65C816Pins
            ? !IsStalled && !IsW65C816RwbLow && W65C816Qualifier == W65C816BusAccess.OpcodeFetch
            : (_flags & OpcodeFetchFlag) != 0;

        init
        {
            if (!HasW65C816Pins)
            {
                _flags = value ? (byte)(_flags | OpcodeFetchFlag) : (byte)(_flags & ~OpcodeFetchFlag);
            }
        }
    }

    /// <summary>
    ///  Gets whether the bus cycle was held by RDY and did not advance CPU execution.
    /// </summary>
    public bool IsStalled
    {
        get => (_flags & StalledFlag) != 0;
        init => _flags = value ? (byte)(_flags | StalledFlag) : (byte)(_flags & ~StalledFlag);
    }

    /// <summary>
    ///  Gets whether the cycle moved a word, the bytes at <see cref="Address"/> and the one after it, high byte first,
    ///  as a 68000's word cycle does; otherwise it moved the one byte at <see cref="Address"/>.
    /// </summary>
    public bool IsWord
    {
        get => (_flags & (WordFlag | W65C816PinsFlag)) == WordFlag;
        init
        {
            if (!HasW65C816Pins)
            {
                _flags = value ? (byte)(_flags | WordFlag) : (byte)(_flags & ~WordFlag);
            }
            else if (value)
            {
                throw new ArgumentException("A W65C816S cycle cannot transfer a word.", nameof(value));
            }
        }
    }

    /// <summary>
    ///  Gets the asserted W65C816S sideband signals, or <see langword="null"/> when these pins are not recorded.
    /// </summary>
    public W65C816BusAccess? W65C816Access => HasW65C816Pins
        ? (W65C816BusAccess)((_flags >> W65C816AccessShift) & W65C816AccessBits)
        : null;

    /// <summary>
    ///  Gets whether the recorded W65C816S RWB pin is low, even if the cycle did not write memory.
    ///  Only meaningful when <see cref="W65C816Access"/> has a value.
    /// </summary>
    public bool IsW65C816RwbLow => (_flags & W65C816RwbLowFlag) != 0;

    private bool HasW65C816Pins => (_flags & W65C816PinsFlag) != 0;

    private W65C816BusAccess W65C816Qualifier =>
        (W65C816BusAccess)((_flags >> W65C816AccessShift) & (byte)W65C816BusAccess.OpcodeFetch);
}
