// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Numerics;
using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Ti99;

/// <summary>
///  Myarc's DDCC-1 disk controller card for the Peripheral Expansion System: a Western Digital WD1770 for up to four
///  5¼-inch drives, double sided, in single or double density, with an 8 KB DSR ROM in two banks and 2 KB of RAM.
/// </summary>
/// <remarks>
///  <para>
///   From Paolo Bagnaresi's notes on the card, <i>The PAL12L6 of the Myarc Floppy Disk Controller</i> and <i>Myarc Disk
///   Controller CRU Informations</i> (in the TI Hardware Manual Compendium), Myarc's <i>Disk Memory System</i> manual
///   (Appendix D) and the WD177X-00 data sheet:
///  </para>
///  <list type="bullet">
///   <item>
///    <description>
///     The DSR ROM's 4 KB banks are at <c>&gt;4000</c>-<c>&gt;4FFF</c>, the RAM at <c>&gt;5000</c>-<c>&gt;57FF</c>, and the
///     1770 at the odd bytes of <c>&gt;5F00</c>-<c>&gt;5FFF</c>, its four registers repeating.
///    </description>
///   </item>
///   <item>
///    <description>
///     CRU outputs: 0 the card; 2 the side select; 3 both the density and the ROM bank, set for single density and the
///     second bank; and 4-7 the selects of drives 1-4.
///    </description>
///   </item>
///   <item>
///    <description>
///     CRU inputs: 0 the 1770's INTRQ, 1 its DRQ, 2 0 when a jumper turns off the check after a write, 4-7 the switches
///     of drives 4-1, 1 for open.
///    </description>
///   </item>
///   <item>
///    <description>
///     The switches choose a drive's step time: closed 20 ms, as shipped, and open 6 ms (Appendix D). The DSR ROM reads
///     them and gives the 1770 the rate; Bagnaresi's notes have them mark 80-track drives instead.
///    </description>
///   </item>
///   <item>
///    <description>
///     The card doesn't hold READY: the program polls DRQ, from the scratchpad, as the density it needs may switch the
///     ROM's bank away.
///    </description>
///   </item>
///  </list>
///  <para>
///   The model's reading where these are silent: the 1770's motor output runs the drives' motors; CRU output 1, which
///   the ROM sets and the notes only guess at, does nothing; input 2's jumper leaves the check on; CRU input 3 reads as
///   1; and with more than one drive select set, the lowest is the drive.
///  </para>
/// </remarks>
public sealed class Ti99MyarcController : Ti99FloppyCard
{
    /// <summary>
    ///  The drives the card controls.
    /// </summary>
    public const int MaximumDrives = 4;

    /// <summary>
    ///  The DSR ROM's size, both banks.
    /// </summary>
    public const int RomSize = 2 * BankSize;

    /// <summary>
    ///  The RAM's size.
    /// </summary>
    public const int RamSize = 0x800;

    /// <summary>
    ///  The RAM's first address.
    /// </summary>
    public const ushort RamStart = 0x5000;

    /// <summary>
    ///  The first address of the 1770's registers.
    /// </summary>
    public const ushort RegisterStart = 0x5F00;

    private const int BankSize = 0x1000;

    // The CRU outputs.
    private const int SideBit = 2;
    private const int SingleDensityBit = 3;
    private const int FirstDriveBit = 4;
    private const int OutputBits = 8;

    // The WD1770's step rates in milliseconds (WD177X-00 data sheet, Type I commands).
    private static readonly int[] s_stepRates = [6, 12, 20, 30];

    private readonly byte[] _ram = new byte[RamSize];
    private byte _outputs;

    /// <summary>
    ///  Creates the card with its DSR ROM.
    /// </summary>
    /// <param name="dsrRom">The DSR ROM's 8 KB, the bank with the DSR's header first.</param>
    /// <param name="connectedDrives">The drives connected to the card, 1 to 4, from drive 1.</param>
    /// <exception cref="ArgumentException"><paramref name="dsrRom"/> is not 8 KB.</exception>
    /// <exception cref="ArgumentOutOfRangeException"><paramref name="connectedDrives"/> is not 1 to 4.</exception>
    public Ti99MyarcController(ReadOnlyMemory<byte> dsrRom, int connectedDrives = MaximumDrives)
        : base(
            dsrRom,
            new(ControllerHz, wd1772: true) { StepRates = s_stepRates },
            connectedDrives,
            MaximumDrives,
            DriveInfo)
    {
        if (dsrRom.Length != RomSize)
        {
            throw new ArgumentException($"The DSR ROM is {RomSize} bytes, not {dsrRom.Length}.", nameof(dsrRom));
        }
    }

    /// <summary>
    ///  Gets the CRU outputs, the first as bit 0, as last written.
    /// </summary>
    public byte Outputs => _outputs;

    /// <summary>
    ///  Gets or sets the drives' switches, drive 1's as bit 0, a bit 1 for open; all are closed by default.
    /// </summary>
    public byte Switches { get; set; }

    /// <summary>
    ///  Gets whether the DSR ROM's second bank is in, which goes with single density.
    /// </summary>
    public bool IsSecondBank => Output(SingleDensityBit);

    /// <inheritdoc/>
    public override bool MotorOn => Controller.MotorOn;

    /// <inheritdoc/>
    public override byte? ReadMemory(ushort address) =>
        IsRegister(address) ? Controller.Read(Register(address)) : PeekMemory(address);

    /// <inheritdoc/>
    public override byte? PeekMemory(ushort address)
    {
        if (!IsDsrSelected)
        {
            return null;
        }

        if (IsRegister(address))
        {
            return Controller.Peek(Register(address));
        }

        if (IsRam(address))
        {
            return _ram[address - RamStart];
        }

        return address is >= DsrStart and < RamStart
            ? DsrRom.Span[address - DsrStart + (IsSecondBank ? BankSize : 0)]
            : null;
    }

    /// <inheritdoc/>
    public override void WriteMemory(ushort address, byte value)
    {
        if (IsRegister(address))
        {
            Controller.Write(Register(address), value);
        }
        else if (IsRam(address))
        {
            _ram[address - RamStart] = value;
        }
    }

    /// <inheritdoc/>
    public override MemoryKind KindAt(ushort address)
    {
        if (IsRam(address))
        {
            return MemoryKind.Ram;
        }

        return IsRegister(address) ? MemoryKind.Io : base.KindAt(address);
    }

    /// <inheritdoc/>
    public override void PowerOn()
    {
        base.PowerOn();
        _outputs = 0;
        Array.Clear(_ram);
        Controller.Reset();
        Select();
    }

    /// <inheritdoc/>
    protected override bool? ReadBlockBit(int bit) => bit switch
    {
        0 => Controller.InterruptRequest,
        1 => Controller.DataRequest,
        2 or 3 => true,
        >= FirstDriveBit and < OutputBits => (Switches & (1 << (OutputBits - 1 - bit))) != 0,
        _ => null
    };

    /// <inheritdoc/>
    protected override void WriteBlockBit(int bit, bool value)
    {
        if (bit >= OutputBits)
        {
            return;
        }

        _outputs = value ? (byte)(_outputs | (1 << bit)) : (byte)(_outputs & ~(1 << bit));
        Select();
    }

    private static DeviceInfo DriveInfo(int drive) => DescribeDrive(
        drive,
        "5¼-inch double-sided double-density floppy drive",
        $"WD1770 on Myarc's disk controller card, CRU >1100 bit {FirstDriveBit + drive}");

    // The 1770's register for an address: A13 on its A1, A14 on its A0.
    private static int Register(ushort address) => (address >> 1) & 3;

    private bool IsRegister(ushort address) =>
        IsDsrSelected && (address & 1) != 0 && address is >= RegisterStart and < 0x6000;

    private bool IsRam(ushort address) => IsDsrSelected && address is >= RamStart and < RamStart + RamSize;

    private bool Output(int bit) => (_outputs & (1 << bit)) != 0;

    private void Select()
    {
        int drives = _outputs >> FirstDriveBit;
        Controller.SelectDrive(drives == 0 ? -1 : BitOperations.TrailingZeroCount(drives), Output(SideBit) ? 1 : 0);
        Controller.SetDensity(!Output(SingleDensityBit));
    }
}
