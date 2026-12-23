// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Alto;

namespace Retrocore.Machines.Alto;

/// <summary>
///  The Alto's main memory: up to four 64K-word banks, the extended memory option's bank registers, the Alto II's
///  memory error registers, and the I/O page the devices answer.
/// </summary>
/// <remarks>
///  <para>
///   From the <i>Alto Hardware Manual</i> (May 1979), section 2.3 and appendix B. Addresses 177000B-177777B, the top
///   512 words of every bank, are the I/O page, which the bank registers don't map: a device registered with
///   <see cref="MapIo"/> answers there, whatever the bank. Each task has a bank register at 177740B plus its number:
///   bits 12-13 (the manual numbers bits from the most significant, 0) are the bank of its normal references, bits
///   14-15 of its extended ones (<c>XMAR&lt;-</c>). Booting clears them, so every task uses bank 0. Without the
///   extended memory option there is one bank and no bank registers.
///  </para>
///  <para>
///   Bits 0-11 of a bank register are undefined in the manual; they read as 0 here. An I/O address no device answers
///   reads 177777B, as the processor bus's undriven bits read ones, and ignores stores; the manual doesn't say what
///   the memory bus does there.
///  </para>
///  <para>
///   The memory keeps no check bits: the error correction of section 5.5 never finds an error, so the parity task is
///   never woken. MEAR (177024B) reports the address of the most recent reference to true memory, as it does when no
///   error has occurred (<see cref="StartReference"/>). MESR (177025B) is low true, so with no error it reads 177777B;
///   that its bank bits, 14-15, read ones too with the extended memory option is an assumption, as the manual gives
///   them only for an error, or -1 without the option. A store into MESR, which resets the error logic, changes
///   nothing. MECR (177026B) is only for stores, which change nothing either: the memory board has no way to put it on
///   the bus (<see cref="AltoIoDecodeProms"/>), so it reads 177777B here, as an address that no device answers.
///  </para>
///  <para>
///   The Alto I has 64K words and none of these registers. An I/O address that no device answers reads 0 there: the
///   lines of its memory data bus are low true and pulled up (its memory interface's sheets, pages 65-71 of the plans
///   repository's <c>AltoI_Schematics.pdf</c>).
///  </para>
/// </remarks>
public sealed class AltoMemory
{
    /// <summary>
    ///  The words in a bank.
    /// </summary>
    public const int BankWords = 0x10000;

    /// <summary>
    ///  The first address of the I/O page, 177000B.
    /// </summary>
    public const ushort IoPage = 0xFE00;

    /// <summary>
    ///  The emulator's bank register, 177740B; task N's is at this plus N.
    /// </summary>
    public const ushort BankRegisters = 0xFFE0;

    /// <summary>
    ///  The memory error address register, 177024B.
    /// </summary>
    public const ushort ErrorAddress = 0xFE14;

    /// <summary>
    ///  The memory error status register, 177025B.
    /// </summary>
    public const ushort ErrorStatus = 0xFE15;

    /// <summary>
    ///  The memory error control register, 177026B.
    /// </summary>
    public const ushort ErrorControl = 0xFE16;

    private const int IoWords = BankWords - IoPage;
    private const int Tasks = 16;
    private const ushort LastBankRegister = BankRegisters + Tasks - 1;

    private readonly bool _altoI;
    private readonly ushort[][] _banks;
    private readonly byte[] _bankRegisters = new byte[Tasks];
    private readonly Func<ushort>?[] _ioReads = new Func<ushort>?[IoWords];
    private readonly Action<ushort>?[] _ioWrites = new Action<ushort>?[IoWords];
    private ushort _errorAddress;

    /// <summary>
    ///  Creates the memory, cleared.
    /// </summary>
    /// <param name="extended">Whether the extended memory option is fitted: four banks and the bank registers.</param>
    /// <param name="model">The model, the Alto II if it isn't given.</param>
    /// <exception cref="ArgumentException">The Alto I is given the option, which is the Alto II's.</exception>
    public AltoMemory(bool extended, AltoModel model = AltoModel.AltoII)
    {
        _altoI = model == AltoModel.AltoI;
        if (_altoI && extended)
        {
            throw new ArgumentException("The Alto I has 64K words of memory.", nameof(extended));
        }

        Extended = extended;
        _banks = new ushort[extended ? 4 : 1][];
        for (int i = 0; i < _banks.Length; i++)
        {
            _banks[i] = new ushort[BankWords];
        }
    }

    /// <summary>
    ///  Gets whether the extended memory option is fitted.
    /// </summary>
    public bool Extended { get; }

    /// <summary>
    ///  Gets the number of 64K-word banks.
    /// </summary>
    public int BankCount => _banks.Length;

    /// <summary>
    ///  Gets a bank's words, the I/O page's included, which only references from the processor don't reach.
    /// </summary>
    /// <param name="bank">The bank, from 0.</param>
    /// <returns>The bank's 65,536 words.</returns>
    public Span<ushort> Bank(int bank) => _banks[bank];

    /// <summary>
    ///  Gets a task's bank register, its low four bits.
    /// </summary>
    /// <param name="task">The task, 0 to 15.</param>
    /// <returns>The normal bank times 4 plus the extended bank.</returns>
    public int GetBankRegister(int task) => _bankRegisters[task];

    /// <summary>
    ///  Answers reads and stores of an I/O page address with a device's register.
    /// </summary>
    /// <param name="address">The address, 177000B-177777B.</param>
    /// <param name="read">Reads the register, or <see langword="null"/> to read as an unused address.</param>
    /// <param name="write">Stores into the register, or <see langword="null"/> to ignore stores.</param>
    /// <exception cref="ArgumentOutOfRangeException">
    ///  <paramref name="address"/> is not in the I/O page, or is one the memory answers itself.
    /// </exception>
    public void MapIo(ushort address, Func<ushort>? read, Action<ushort>? write)
    {
        ArgumentOutOfRangeException.ThrowIfLessThan(address, IoPage);
        bool bankRegister = Extended && address is >= BankRegisters and <= LastBankRegister;
        if ((!_altoI && address is >= ErrorAddress and <= ErrorControl) || bankRegister)
        {
            throw new ArgumentOutOfRangeException(nameof(address), "The memory answers this address itself.");
        }

        _ioReads[address - IoPage] = read;
        _ioWrites[address - IoPage] = write;
    }

    /// <summary>
    ///  Does what booting does to memory: clears the bank registers. The hardware also sets MECR to all ones,
    ///  which disables the error interrupts that this memory never has.
    /// </summary>
    public void Boot()
    {
        Array.Clear(_bankRegisters);
    }

    /// <summary>
    ///  Notes the start of a reference to true memory, whose address MEAR, a shadow of MAR, then reports.
    /// </summary>
    /// <param name="address">The reference's address.</param>
    public void StartReference(ushort address) => _errorAddress = address;

    /// <summary>
    ///  Reads a word for a task's reference.
    /// </summary>
    /// <param name="task">The task that started the reference.</param>
    /// <param name="address">The 16-bit address.</param>
    /// <param name="extended">Whether the reference is to the task's alternate bank.</param>
    /// <returns>The word.</returns>
    public ushort Read(int task, ushort address, bool extended)
    {
        if (address < IoPage)
        {
            return _banks[BankOf(task, extended)][address];
        }

        if (_altoI)
        {
            return _ioReads[address - IoPage]?.Invoke() ?? 0;
        }

        return address switch
        {
            ErrorAddress => _errorAddress,
            ErrorStatus or ErrorControl => 0xFFFF,
            >= BankRegisters and <= LastBankRegister when Extended => _bankRegisters[address - BankRegisters],
            _ => _ioReads[address - IoPage]?.Invoke() ?? 0xFFFF,
        };
    }

    /// <summary>
    ///  Stores a word for a task's reference.
    /// </summary>
    /// <param name="task">The task that started the reference.</param>
    /// <param name="address">The 16-bit address.</param>
    /// <param name="extended">Whether the reference is to the task's alternate bank.</param>
    /// <param name="value">The word.</param>
    public void Write(int task, ushort address, bool extended, ushort value)
    {
        if (address < IoPage)
        {
            _banks[BankOf(task, extended)][address] = value;
            return;
        }

        switch (address)
        {
            case ErrorAddress or ErrorStatus or ErrorControl when !_altoI:
                break;
            case >= BankRegisters and <= LastBankRegister when Extended:
                _bankRegisters[address - BankRegisters] = (byte)(value & 0xF);
                break;
            default:
                _ioWrites[address - IoPage]?.Invoke(value);
                break;
        }
    }

    private int BankOf(int task, bool extended)
    {
        int register = _bankRegisters[task];
        return extended ? register & 3 : register >> 2;
    }
}
