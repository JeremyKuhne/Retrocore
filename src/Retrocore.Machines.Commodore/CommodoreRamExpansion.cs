// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Commodore;

/// <summary>
///  Commodore's RAM Expansion Units, the 1700 (128K), the 1764 (256K) and the 1750 (512K), in the 64's or the 128's
///  expansion port: their RAM, which the processor never sees, and the 8726 RAM Expansion Controller that moves blocks
///  between it and the computer's memory.
/// </summary>
/// <remarks>
///  <para>
///   From Commodore's <em>1764 RAM Expansion Module User's Guide</em> (section 4) and <em>1700/1750 RAM Expansion Module
///   User's Guide</em>, COMPUTE!'s <em>Mapping the Commodore 128</em> (<c>$DF00</c>), and Wolfgang Moser's
///   <em>Technical Reference Documentation: Commodore RAM Expansion Unit Controller, 8726R1</em> (2008), which tested
///   real units. The registers are at I/O 2, <c>$DF00-$DF0A</c>: the status, whose bits 7-5 a read clears; the command;
///   the computer's address, the expansion's address and bank, and the length, each low byte first; the interrupt mask;
///   and the address control. They repeat every 32 addresses through the page, and what is not there reads 1.
///  </para>
///  <para>
///   A command with its execute bit set starts at once, or if its bit 4 is clear at the processor's next write to
///   <c>$FF00</c>, by which time the program can have mapped the I/O out. The processor is held off the bus while the
///   bytes move, from the cycle after the write: one a cycle, or for an exchange one every two (the 1700's guide,
///   "Timing": 1 Mbyte a second, and 500 Kbytes), and none while the VIC-II has the bus, which comes first.
///  </para>
///  <para>
///   The VIC-II drops BA three cycles before it takes the bus, and the controller goes on in those without getting
///   further. It reads the same byte of the computer's memory again, and the last read counts once BA is high; it
///   writes the same byte again, which then is done, but it leaves a block's last byte to write until BA is high; and
///   an exchange does both its cycles over (that the first of them write nothing is inferred, as the byte would be
///   lost), but one of the block's last byte ends there. A transfer that would start with BA low waits, but writes the
///   computer's first byte also in a first cycle in which BA falls. These are what the values that VICE's
///   <c>reutiming2</c> programs carry from a 64 with the older VIC-II show, with its <c>spritetiming</c> and
///   <c>badoublewrite</c>. With the newer VIC-II a read as BA falls may find the RAM under the I/O instead, which isn't
///   modelled.
///  </para>
///  <para>
///   Each address moves on after each byte unless the address control fixes it: the computer's from <c>$FFFF</c> to
///   <c>$0000</c>, the expansion's into the next bank and from bank 7 to bank 0, or on a 1700 from bank 1 too. The
///   length counts down to 1, not 0, and a length of 0 is 64K. A comparison stops one cycle after a byte that differs,
///   its addresses one past it, or with that byte when it is the block's last, which sets the end of the block too. In
///   the cycle after, it compares the next byte, and if that is the block's last it sets the end of the block as well:
///   whether it is the same or not by the reference (2.3.6), but only if it is the same by the results its author's
///   later QuickReuTest carries, which are followed here. With the command's bit 5 set, the addresses, the bank and the
///   length go back to what was last written to them.
///  </para>
///  <para>
///   A write to a byte of an address or the length brings back the other byte last written with it (the reference, 3.2,
///   its "half-autoload bug"); the bank is by itself. A 1700's two banks repeat through all eight. A 1764's banks 4 to
///   7 have no RAM, and a read there finds what the unit's data bus last held: the byte last written, or after a
///   transfer to the computer the one after its last, which the controller has fetched already (VICE's
///   <c>floatingbus</c> programs, from a real 1764). The RAM powers up as those programs and <c>raminitpattern</c>
///   found a real 1764's; that the other units' does the same is inferred.
///  </para>
///  <para>
///   Read from the documents rather than in them: an interrupt is asserted while its mask and its flag are both set.
///  </para>
/// </remarks>
internal sealed class CommodoreRamExpansion
{
    // The status register's bits.
    private const int InterruptPending = 0x80;
    private const int EndOfBlock = 0x40;
    private const int Fault = 0x20;
    private const int LargeChips = 0x10;

    // The command register's bits, and its value after a reset.
    private const int Execute = 0x80;
    private const int AutoLoad = 0x20;
    private const int NoFF00 = 0x10;
    private const int Exchange = 2;
    private const int Compare = 3;
    private const byte CommandReset = NoFF00;

    // The address control register's bits.
    private const int FixComputer = 0x80;
    private const int FixExpansion = 0x40;

    private readonly byte[] _ram;
    private readonly int _lastBank;

    // The registers as they run, and as last written, which AutoLoad brings back.
    private int _computer;
    private int _expansion;
    private int _bank;
    private int _length = 0xFFFF;
    private int _computerBase;
    private int _expansionBase;
    private int _bankBase;
    private int _lengthBase = 0xFFFF;

    private byte _command = CommandReset;
    private byte _interruptMask;
    private byte _addressControl;
    private int _flags;

    // A command has begun, but no cycle of it yet.
    private bool _starting;

    // The byte written to the computer is done, but BA is low, so the addresses move on as it rises.
    private bool _written;

    // A comparison found a byte that differs, and has one more cycle.
    private bool _mismatched;

    // The unit's data bus, which holds its last byte while no RAM drives it.
    private byte _dataBus;

    // An exchange's two bytes, between its cycle that reads and its cycle that writes.
    private bool _exchanging;
    private byte _fromComputer;
    private byte _fromExpansion;

    /// <summary>
    ///  Creates the unit, its RAM as it powers up.
    /// </summary>
    /// <param name="kilobytes">Its RAM: 128 for a 1700, 256 for a 1764 or 512 for a 1750.</param>
    public CommodoreRamExpansion(int kilobytes)
    {
        if (kilobytes is not (128 or 256 or 512))
        {
            throw new ArgumentOutOfRangeException(nameof(kilobytes), "A unit has 128, 256 or 512 KB.");
        }

        _ram = new byte[kilobytes * 1024];

        // $FF, $00, $00, $FF and so on, and the inverse in the second 128K and the fourth.
        for (int offset = 0; offset < _ram.Length; offset++)
        {
            bool set = (((offset + 1) >> 1) & 1) == ((offset >> 17) & 1);
            _ram[offset] = set ? (byte)0xFF : (byte)0;
        }

        _lastBank = (kilobytes / 64) - 1;
    }

    /// <summary>
    ///  Gets the unit's RAM, 64K to a bank.
    /// </summary>
    public Span<byte> Ram => _ram;

    /// <summary>
    ///  Gets the model: 1700, 1764 or 1750.
    /// </summary>
    public int Model => _lastBank switch
    {
        1 => 1700,
        3 => 1764,
        _ => 1750
    };

    /// <summary>
    ///  Gets whether the controller has the bus, or takes it as soon as the VIC-II lets it, so the processor is held.
    /// </summary>
    public bool HasBus { get; private set; }

    /// <summary>
    ///  Gets whether the controller asserts IRQ.
    /// </summary>
    public bool InterruptRequested => (_interruptMask & 0x80) != 0 && (_interruptMask & _flags) != 0;

    /// <summary>
    ///  Resets the controller, as the computer's RESET line does: the RAM keeps what it holds.
    /// </summary>
    public void Reset()
    {
        HasBus = false;
        _exchanging = false;
        (_computer, _expansion, _bank, _length) = (0, 0, 0, 0xFFFF);
        (_computerBase, _expansionBase, _bankBase, _lengthBase) = (0, 0, 0, 0xFFFF);
        _command = CommandReset;
        _interruptMask = 0;
        _addressControl = 0;
        _flags = 0;
    }

    /// <summary>
    ///  Reads a register.
    /// </summary>
    /// <param name="address">The address, whose low five bits choose it.</param>
    /// <param name="sideEffects">Whether a read of the status clears its flags, which a debugger's does not.</param>
    /// <returns>The register.</returns>
    public byte Read(int address, bool sideEffects = true)
    {
        switch (address & 0x1F)
        {
            case 0:
                int pending = InterruptRequested ? InterruptPending : 0;
                int size = _lastBank > 1 ? LargeChips : 0;
                int status = _flags | pending | size;
                if (sideEffects)
                {
                    _flags = 0;
                }

                return (byte)status;
            case 1:
                return _command;
            case 2:
                return (byte)_computer;
            case 3:
                return (byte)(_computer >> 8);
            case 4:
                return (byte)_expansion;
            case 5:
                return (byte)(_expansion >> 8);
            case 6:
                return (byte)(_bank | 0xF8);
            case 7:
                return (byte)_length;
            case 8:
                return (byte)(_length >> 8);
            case 9:
                return (byte)(_interruptMask | 0x1F);
            case 0xA:
                return (byte)(_addressControl | 0x3F);
            default:
                return 0xFF;
        }
    }

    /// <summary>
    ///  Writes a register. A command to run at once takes the bus from the next cycle.
    /// </summary>
    /// <param name="address">The address, whose low five bits choose it.</param>
    /// <param name="value">The byte.</param>
    public void Write(int address, byte value)
    {
        switch (address & 0x1F)
        {
            case 1:
                _command = value;
                if ((value & (Execute | NoFF00)) == (Execute | NoFF00))
                {
                    Start();
                }

                break;
            case 2:
                _computer = _computerBase = Low(_computerBase, value);
                break;
            case 3:
                _computer = _computerBase = High(_computerBase, value);
                break;
            case 4:
                _expansion = _expansionBase = Low(_expansionBase, value);
                break;
            case 5:
                _expansion = _expansionBase = High(_expansionBase, value);
                break;
            case 6:
                _bank = value & 7;
                _bankBase = _bank;
                break;
            case 7:
                _length = _lengthBase = Low(_lengthBase, value);
                break;
            case 8:
                _length = _lengthBase = High(_lengthBase, value);
                break;
            case 9:
                _interruptMask = (byte)(value & 0xE0);
                break;
            case 0xA:
                _addressControl = (byte)(value & 0xC0);
                break;
        }

        static int Low(int register, byte value) => (register & 0xFF00) | value;
        static int High(int register, byte value) => (register & 0x00FF) | (value << 8);
    }

    /// <summary>
    ///  Tells the controller that the processor wrote <c>$FF00</c>, which starts a command that waits for it.
    /// </summary>
    public void FF00Written()
    {
        if ((_command & (Execute | NoFF00)) == Execute)
        {
            Start();
        }
    }

    /// <summary>
    ///  Runs one of the cycles in which <see cref="HasBus"/> and the VIC-II has not taken the bus.
    /// </summary>
    /// <param name="bus">The computer's memory.</param>
    /// <param name="busRequestCycles">The cycles BA has been low for, this one included, or 0 while it is high.</param>
    public void StepCycle(IRamExpansionBus bus, int busRequestCycles = 0)
    {
        bool available = busRequestCycles == 0;
        if (_written && available)
        {
            _written = false;
            Advance();
            _length = (_length - 1) & 0xFFFF;
        }

        ushort address = (ushort)_computer;
        if (_starting && !available)
        {
            // A write as BA falls reaches the computer, but is done again.
            if (busRequestCycles == 1 && (_command & 3) == 1)
            {
                bus.WriteForDma(address, ReadRam());
            }

            return;
        }

        _starting = false;
        bool last = _length == 1;
        bool matched = true;
        switch (_command & 3)
        {
            case 0:
                byte read = bus.ReadForDma(address);
                if (!available)
                {
                    return;
                }

                WriteRam(read);
                break;
            case 1 when last && !available:
                return;
            case 1:
                bus.WriteForDma(address, ReadRam());
                if (!available)
                {
                    _written = true;
                    return;
                }

                break;
            case Exchange when !_exchanging:
                _fromComputer = bus.ReadForDma(address);
                _fromExpansion = ReadRam();
                _exchanging = true;
                return;
            case Exchange:
                _exchanging = false;
                if (!available && !last)
                {
                    return;
                }

                bus.WriteForDma(address, _fromExpansion);
                WriteRam(_fromComputer);
                break;
            case Compare:
                byte compared = bus.ReadForDma(address);
                if (!available)
                {
                    return;
                }

                matched = compared == ReadRam();
                if (_mismatched)
                {
                    End(last && matched ? Fault | EndOfBlock : Fault);
                    return;
                }

                break;
        }

        Advance();
        if ((_command & 3) == 1)
        {
            // The controller fetches the next byte already.
            ReadRam();
        }

        if (last)
        {
            End(matched ? EndOfBlock : Fault | EndOfBlock);
            return;
        }

        _length = (_length - 1) & 0xFFFF;
        _mismatched = !matched;
    }

    // Moves the addresses on past a byte.
    private void Advance()
    {
        if ((_addressControl & FixComputer) == 0)
        {
            _computer = (_computer + 1) & 0xFFFF;
        }

        if ((_addressControl & FixExpansion) == 0)
        {
            _expansion = (_expansion + 1) & 0xFFFF;
            if (_expansion == 0)
            {
                _bank = _lastBank == 1 && _bank == 1 ? 0 : (_bank + 1) & 7;
            }
        }
    }

    private int Offset => ((_bank & _lastBank) << 16) | _expansion;

    // A 1764 has no RAM in its upper four banks.
    private bool HasRam => _lastBank != 3 || _bank <= _lastBank;

    private byte ReadRam()
    {
        if (HasRam)
        {
            _dataBus = _ram[Offset];
        }

        return _dataBus;
    }

    private void WriteRam(byte value)
    {
        _dataBus = value;
        if (HasRam)
        {
            _ram[Offset] = value;
        }
    }

    // Takes the bus from the next cycle. The execute bit clears once the command begins (Mapping, $DF01).
    private void Start()
    {
        _command = (byte)(_command & ~Execute);
        HasBus = true;
        _starting = true;
        _exchanging = false;
        _written = false;
        _mismatched = false;
    }

    // Gives the bus back, and sets the command's $FF00 bit again, as each command does.
    private void End(int flag)
    {
        HasBus = false;
        _flags |= flag;
        _command |= NoFF00;
        if ((_command & AutoLoad) != 0)
        {
            (_computer, _expansion, _bank, _length) = (_computerBase, _expansionBase, _bankBase, _lengthBase);
        }
    }
}
