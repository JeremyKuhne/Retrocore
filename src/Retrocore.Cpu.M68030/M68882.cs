// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M68030;

/// <summary>
///  A Motorola 68882 floating-point coprocessor: its registers, what it calculates, and the exceptions it has waiting.
/// </summary>
/// <remarks>
///  <para>
///   Written from the MC68881/MC68882 User's Manual, first edition (Motorola, 1987). One belongs to one
///   <see cref="M68030Processor{TBus}"/>, which runs the coprocessor's instructions and keeps the time.
///  </para>
///  <para>
///   The processor calls the chip's operations directly, where the real ones exchange commands and answers in bus
///   cycles of CPU space. So a program that uses <c>MOVES</c> to read the coprocessor's interface registers doesn't
///   find it, and there are no protocol violations.
///  </para>
/// </remarks>
public sealed partial class M68882
{
    /// <summary>
    ///  The longwords of an idle state frame (figure 6-5).
    /// </summary>
    internal const int FrameLongs = 15;

    /// <summary>
    ///  An idle state frame's format word: the version, and the bytes after the first longword.
    /// </summary>
    internal const uint IdleFormat = 0x1F38;

    // The places of an idle state frame's longwords.
    private const int CommandPlace = 1;
    private const int ExceptionalPlace = 10;
    private const int OperandPlace = 13;
    private const int FlagsPlace = 14;

    // The flags with no instruction waiting, no valid operand register and no protocol violation, and the one that is
    // clear when an exception waits (table 6-4).
    private const uint QuietFlags = 0x7400_FFFF;
    private const uint NothingPending = 1 << 27;

    // FPCR's enable byte and mode byte, and FPSR without the bits that are always zero (figures 2-2 to 2-7).
    private const uint ControlBits = 0xFFF0;
    private const uint StatusBits = 0x0FFF_FFF8;

    // FPSR's condition codes.
    private const uint Negative = 1 << 27;
    private const uint Zero = 1 << 26;
    private const uint Infinite = 1 << 25;
    private const uint NotANumber = 1 << 24;
    private const uint ConditionCodes = Negative | Zero | Infinite | NotANumber;

    // FPSR's accrued bit of an invalid operation, IOP.
    private const uint InvalidOperation = 1 << 7;

    private readonly M68882Extended[] _registers = new M68882Extended[8];
    private uint _control;
    private uint _status;
    private uint _instructionAddress;

    // What only a state frame shows.
    private uint _command;
    private M68882Extended _exceptional;
    private bool _isPending;
    private bool _isUsed;

    /// <summary>
    ///  Creates a coprocessor that has been reset.
    /// </summary>
    public M68882() => Reset();

    /// <summary>
    ///  Gets or sets a floating-point data register.
    /// </summary>
    /// <param name="register">Its number, 0 to 7.</param>
    public M68882Extended this[int register]
    {
        get => _registers[register];
        set
        {
            _registers[register] = value;
            _isUsed = true;
        }
    }

    /// <summary>
    ///  Gets or sets the control register, FPCR. Its unused bits stay zero.
    /// </summary>
    public uint Control
    {
        get => _control;
        set
        {
            _control = value & ControlBits;
            _isUsed = true;
        }
    }

    /// <summary>
    ///  Gets or sets the status register, FPSR. Its unused bits stay zero. Setting it raises no exception.
    /// </summary>
    public uint Status
    {
        get => _status;
        set
        {
            _status = value & StatusBits;
            _isUsed = true;
        }
    }

    /// <summary>
    ///  Gets or sets the instruction address register, FPIAR.
    /// </summary>
    public uint InstructionAddress
    {
        get => _instructionAddress;
        set
        {
            _instructionAddress = value;
            _isUsed = true;
        }
    }

    /// <summary>
    ///  Gets the vector of the exception that the next instruction takes, or 0 for none.
    /// </summary>
    internal uint PendingVector => _isPending ? GetVector() : 0;

    /// <summary>
    ///  Gets whether nothing has used the coprocessor since a reset, so that its state frame is empty.
    /// </summary>
    internal bool IsNull => !_isUsed;

    /// <summary>
    ///  Gets whether results are rounded to single or double precision.
    /// </summary>
    internal bool RoundsToLess => (_control & 0xC0) != 0;

    /// <summary>
    ///  Gets whether an inexact result is an enabled exception.
    /// </summary>
    internal bool TrapsInexact => (Enabled & M68882Exceptions.Inexact) != 0;

    /// <summary>
    ///  Gets or sets the clock at which the coprocessor is done with what it has.
    /// </summary>
    internal long FreeAt { get; set; }

    /// <summary>
    ///  Gets or sets the data registers, a bit for each, that get a result then.
    /// </summary>
    internal uint BusyRegisters { get; set; }

    // The exceptions of the last instruction, and those that are enabled.
    private M68882Exceptions Raised => (M68882Exceptions)(_status >> 8);

    private M68882Exceptions Enabled => (M68882Exceptions)(_control >> 8);

    /// <summary>
    ///  Resets the coprocessor: the registers get NaNs, and the others zeros (6.4.2.1).
    /// </summary>
    public void Reset()
    {
        Array.Fill(_registers, M68882Extended.NaN);
        _control = 0;
        _status = 0;
        _instructionAddress = 0;
        _command = 0;
        _exceptional = default;
        _isPending = false;
        _isUsed = false;
        FreeAt = 0;
        BusyRegisters = 0;
    }

    /// <summary>
    ///  Notes that an instruction has used the coprocessor.
    /// </summary>
    internal void Use() => _isUsed = true;

    /// <summary>
    ///  Gets a longword of the idle state frame.
    /// </summary>
    /// <param name="index">Its place, 0 for the format word's.</param>
    /// <returns>The longword.</returns>
    internal uint GetFrameLong(int index) => index switch
    {
        0 => IdleFormat << 16,
        CommandPlace => (_command << 16) | 0xFFFF,
        ExceptionalPlace => (uint)_exceptional.High << 16,
        ExceptionalPlace + 1 => (uint)(_exceptional.Mantissa >> 32),
        ExceptionalPlace + 2 => (uint)_exceptional.Mantissa,
        OperandPlace => 0,
        FlagsPlace => QuietFlags | (_isPending ? 0 : NothingPending),
        _ => 0
    };

    /// <summary>
    ///  Ends FSAVE, which leaves no exception waiting.
    /// </summary>
    internal void FinishSave() => _isPending = false;

    /// <summary>
    ///  Starts to load an idle state frame, which ends what the coprocessor does.
    /// </summary>
    internal void BeginRestore()
    {
        _isPending = false;
        _isUsed = true;
        FreeAt = 0;
        BusyRegisters = 0;
    }

    /// <summary>
    ///  Loads a longword of the idle state frame.
    /// </summary>
    /// <param name="index">Its place, from 1.</param>
    /// <param name="value">The longword.</param>
    internal void SetFrameLong(int index, uint value)
    {
        switch (index)
        {
            case CommandPlace:
                _command = value >> 16;
                break;
            case ExceptionalPlace:
                _exceptional = _exceptional with { High = (ushort)(value >> 16) };
                break;
            case ExceptionalPlace + 1:
            case ExceptionalPlace + 2:
                _exceptional = SetMantissa(_exceptional, index - ExceptionalPlace, value);
                break;
            case FlagsPlace:
                _isPending = (value & NothingPending) == 0;
                break;
        }
    }

    /// <summary>
    ///  Gets a longword of a data register as FMOVEM stores it.
    /// </summary>
    /// <param name="register">The register.</param>
    /// <param name="part">The longword, 0 to 2.</param>
    /// <returns>The longword.</returns>
    internal uint GetRegisterLong(int register, int part) => GetLong(_registers[register], part);

    /// <summary>
    ///  Loads a longword of a data register for FMOVEM.
    /// </summary>
    /// <param name="register">The register.</param>
    /// <param name="part">The longword, 0 to 2.</param>
    /// <param name="value">The longword.</param>
    internal void SetRegisterLong(int register, int part, uint value)
    {
        ref M68882Extended number = ref _registers[register];
        number = part == 0 ? number with { High = (ushort)(value >> 16) } : SetMantissa(number, part, value);
        _isUsed = true;
    }

    private static uint GetLong(M68882Extended value, int part) => part switch
    {
        0 => (uint)value.High << 16,
        1 => (uint)(value.Mantissa >> 32),
        _ => (uint)value.Mantissa
    };

    private static M68882Extended SetMantissa(M68882Extended number, int part, uint value) => number with
    {
        Mantissa = part == 1
            ? (number.Mantissa & uint.MaxValue) | ((ulong)value << 32)
            : (number.Mantissa & ~(ulong)uint.MaxValue) | value
    };

    /// <summary>
    ///  Evaluates the condition of a branch, FScc, FDBcc or FTRAPcc (4.4).
    /// </summary>
    /// <param name="predicate">The condition.</param>
    /// <param name="address">The instruction's address.</param>
    /// <param name="isTrue">Whether it is true.</param>
    /// <returns>
    ///  Whether the instruction can go on. If not, it takes the exception for a condition that doesn't expect NaNs.
    /// </returns>
    internal bool TryTest(uint predicate, uint address, out bool isTrue)
    {
        _isUsed = true;
        _command = predicate;
        _isPending = false;
        bool isNegative = (_status & Negative) != 0;
        bool isZero = (_status & Zero) != 0;
        bool isUnordered = (_status & NotANumber) != 0;
        isTrue = (predicate & 15) switch
        {
            0 => false,
            1 => isZero,
            2 => !(isUnordered || isZero || isNegative),
            3 => isZero || !(isUnordered || isNegative),
            4 => isNegative && !(isUnordered || isZero),
            5 => isZero || (isNegative && !isUnordered),
            6 => !(isUnordered || isZero),
            7 => !isUnordered,
            8 => isUnordered,
            9 => isUnordered || isZero,
            10 => isUnordered || !(isNegative || isZero),
            11 => isUnordered || isZero || !isNegative,
            12 => isUnordered || (isNegative && !isZero),
            13 => isUnordered || isZero || isNegative,
            14 => !isZero,
            _ => true
        };

        const uint ExpectsNumbers = 0x10;
        if ((predicate & ExpectsNumbers) == 0 || !isUnordered) { return true; }

        // This changes no other exception bit, and accrues only its own.
        _status |= ((uint)M68882Exceptions.UnorderedCondition << 8) | InvalidOperation;
        if ((Enabled & M68882Exceptions.UnorderedCondition) == 0) { return true; }

        _isPending = true;
        _instructionAddress = address;
        return false;
    }

    // Adds the last instruction's exceptions to those of the accrued exception byte (2.3.4).
    private void Accrue()
    {
        const M68882Exceptions Invalid = M68882Exceptions.UnorderedCondition
            | M68882Exceptions.SignalingNaN
            | M68882Exceptions.OperandError;

        const M68882Exceptions Rounded = M68882Exceptions.InexactDecimal
            | M68882Exceptions.Inexact
            | M68882Exceptions.Overflow;

        const M68882Exceptions TooSmall = M68882Exceptions.Underflow | M68882Exceptions.Inexact;
        M68882Exceptions raised = Raised;
        if ((raised & Invalid) != 0) { _status |= InvalidOperation; }
        if ((raised & M68882Exceptions.Overflow) != 0) { _status |= 1 << 6; }
        if ((raised & TooSmall) == TooSmall) { _status |= 1 << 5; }
        if ((raised & M68882Exceptions.DivideByZero) != 0) { _status |= 1 << 4; }
        if ((raised & Rounded) != 0) { _status |= 1 << 3; }
    }

    // The vector of the enabled exception that comes first, or 0 (figure 2-2 and table 6-1).
    private uint GetVector()
    {
        M68882Exceptions taken = Raised & Enabled;
        if ((taken & M68882Exceptions.UnorderedCondition) != 0) { return 48; }
        if ((taken & M68882Exceptions.SignalingNaN) != 0) { return 54; }
        if ((taken & M68882Exceptions.OperandError) != 0) { return 52; }
        if ((taken & M68882Exceptions.Overflow) != 0) { return 53; }
        if ((taken & M68882Exceptions.Underflow) != 0) { return 51; }
        if ((taken & M68882Exceptions.DivideByZero) != 0) { return 50; }

        // An overflow counts as inexact (6.1.10).
        bool isInexact = (taken & (M68882Exceptions.Inexact | M68882Exceptions.InexactDecimal)) != 0
            || ((Raised & M68882Exceptions.Overflow) != 0 && (Enabled & M68882Exceptions.Inexact) != 0);

        return isInexact ? 49u : 0;
    }
}
