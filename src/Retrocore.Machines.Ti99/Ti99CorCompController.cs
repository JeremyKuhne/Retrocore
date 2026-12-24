// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Ti99;

/// <summary>
///  CorComp's disk controller card for the Peripheral Expansion System: a floppy disk controller of Western Digital's
///  WD179x family for up to four 5¼-inch drives, double sided, in single or double density, with a 16 KB DSR ROM in two
///  banks and a little RAM.
/// </summary>
/// <remarks>
///  <para>
///   The <i>9900 Disk Controller Card</i> manual gives the drives, the disks' sizes, 9 sectors a track in single density
///   and 18 in double, and the switches for the head step time (page 5). CorComp published no description of the
///   hardware, so the rest is what the card's two ROM versions (MAME's <c>ti99_ccdcc</c> and <c>ti99_ccfdc</c>) do with
///   it:
///  </para>
///  <list type="bullet">
///   <item>
///    <description>
///     The controller's registers, the motor strobe, the wait enable, the selects of drives 1-3 and the side select are
///     where TI's card has them, and the bytes aren't inverted. CRU output 8 selects drive 4.
///    </description>
///   </item>
///   <item>
///    <description>
///     CRU output 10 is 1 for single density and 0 for double: the format routines fill a track with <c>&gt;FF</c>, FM's
///     gap, after setting it, and with <c>&gt;4E</c>, MFM's, after clearing it.
///    </description>
///   </item>
///   <item>
///    <description>
///     CRU output 11 switches the DSR ROM's banks: the first, with the DSR's header, while it is 0. The same few
///     instructions near the top of both banks set and clear it.
///    </description>
///   </item>
///   <item>
///    <description>
///     The second bank's first 128 bytes, which one ROM leaves blank and the other blank but for the last word, are RAM
///     on D0-D3 only: the ROM keeps each byte in two, one of them shifted by four bits, and masks off the low half of
///     what it reads back.
///    </description>
///   </item>
///   <item>
///    <description>
///     CRU input 9 is 0 while the motors run. Inputs 17-24 are the switches, 1 for OFF: for drives 1-4, 18, 21, 20 and 19
///     are the step rate's low bit and 22, 23, 24 and 17 its high bit. The other ROM reads 23 and 24 as 15 and 14, as a
///     TMS 9901 whose pins P7 and P8 are also its INT15 and INT14 answers.
///    </description>
///   </item>
///  </list>
///  <para>
///   The model's reading where these are silent: the controller is a WD1793's kind; the strobe holds the motors for the
///   time TI's does; the RAM's D4-D7 read as 0; the RAM is there only with the second bank; and the other CRU inputs
///   aren't driven.
///  </para>
/// </remarks>
public sealed class Ti99CorCompController : Ti99StrobedFloppyCard
{
    /// <summary>
    ///  The drives the card controls.
    /// </summary>
    public const int MaximumDrives = 4;

    /// <summary>
    ///  The DSR ROM's size, both banks.
    /// </summary>
    public const int RomSize = 2 * DsrSpace;

    /// <summary>
    ///  The RAM's bytes, from <c>&gt;4000</c>.
    /// </summary>
    public const int RamSize = 128;

    // The CRU outputs beyond TI's, and how many there are.
    private const int DensityBit = 10;
    private const int BankBit = 11;
    private const int OutputBits = 12;

    // The CRU input for the motors.
    private const int MotorBit = 9;

    // The CRU outputs that select the drives.
    private static readonly int[] s_driveBits = [4, 5, 6, 8];

    // Each drive's step rate in milliseconds, by its two switches, from the manual's page 5: both ON first.
    private static readonly int[] s_stepRates = [3, 6, 10, 15];

    // The switches CRU inputs 17-24 read, by number from 0: switches 1 and 2 are drive 1's, the first the rate's low bit.
    private static readonly int[] s_switches = [7, 0, 6, 4, 2, 1, 3, 5];

    private readonly ReadOnlyMemory<byte> _rom;
    private readonly byte[] _ram = new byte[RamSize];

    /// <summary>
    ///  Creates the card with its DSR ROM.
    /// </summary>
    /// <param name="dsrRom">The DSR ROM's 16 KB, the bank with the DSR's header first.</param>
    /// <param name="connectedDrives">The drives connected to the card, 1 to 4, from drive 1.</param>
    /// <exception cref="ArgumentException"><paramref name="dsrRom"/> is not 16 KB.</exception>
    /// <exception cref="ArgumentOutOfRangeException"><paramref name="connectedDrives"/> is not 1 to 4.</exception>
    public Ti99CorCompController(ReadOnlyMemory<byte> dsrRom, int connectedDrives = MaximumDrives)
        : base(
            FirstBank(dsrRom),
            new(ControllerHz, wd179x: true) { StepRates = s_stepRates },
            connectedDrives,
            s_driveBits,
            OutputBits,
            DriveInfo)
    {
        _rom = dsrRom;
    }

    /// <inheritdoc/>
    public override ReadOnlyMemory<byte> RomImage => _rom;

    /// <summary>
    ///  Gets or sets the eight step time switches, switch 1 as bit 0, a bit 1 for OFF; the even ones are
    ///  OFF, for the 10 ms the card is shipped with (page 4), by default.
    /// </summary>
    public byte Switches { get; set; } = 0xAA;

    /// <summary>
    ///  Gets whether the DSR ROM's second bank is in.
    /// </summary>
    public bool IsSecondBank => Output(BankBit);

    /// <inheritdoc/>
    private protected override bool DoubleDensity => !Output(DensityBit);

    /// <inheritdoc/>
    public override byte? PeekMemory(ushort address)
    {
        if (!IsSecondBank || !IsDsrSelected || address is < DsrStart or >= RegisterStart)
        {
            return base.PeekMemory(address);
        }

        int offset = address - DsrStart;
        return offset < RamSize ? _ram[offset] : _rom.Span[DsrSpace + offset];
    }

    /// <inheritdoc/>
    public override void WriteMemory(ushort address, byte value)
    {
        if (IsRam(address))
        {
            _ram[address - DsrStart] = (byte)(value & 0xF0);
            return;
        }

        base.WriteMemory(address, value);
    }

    /// <inheritdoc/>
    public override MemoryKind KindAt(ushort address) => IsRam(address) ? MemoryKind.Ram : base.KindAt(address);

    /// <inheritdoc/>
    public override void PowerOn()
    {
        base.PowerOn();
        Array.Clear(_ram);
    }

    /// <inheritdoc/>
    protected override bool? ReadBlockBit(int bit) => bit switch
    {
        MotorBit => !MotorOn,
        14 or 15 => Switch(38 - bit),
        >= 17 and <= 24 => Switch(bit),
        _ => null
    };

    private static ReadOnlyMemory<byte> FirstBank(ReadOnlyMemory<byte> dsrRom) => dsrRom.Length == RomSize
        ? dsrRom[..DsrSpace]
        : throw new ArgumentException($"The DSR ROM is {RomSize} bytes, not {dsrRom.Length}.", nameof(dsrRom));

    private static DeviceInfo DriveInfo(int drive) => DescribeDrive(
        drive,
        "5¼-inch double-sided double-density floppy drive",
        $"WD179x on CorComp's disk controller card, CRU >1100 bit {s_driveBits[drive]}");

    private bool Switch(int bit) => (Switches & (1 << s_switches[bit - 17])) != 0;

    private bool IsRam(ushort address) => IsDsrSelected && IsSecondBank && address is >= DsrStart and < DsrStart + RamSize;
}
