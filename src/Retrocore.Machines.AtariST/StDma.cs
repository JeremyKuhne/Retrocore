// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Machines.AtariST;

/// <summary>
///  The Atari ST's disk DMA chip: the way to the floppy disk controller's registers and to the hard disk port, and a
///  channel that moves their bytes to and from memory.
/// </summary>
/// <remarks>
///  <para>
///   The mode register at <c>$FF8606</c> says what <c>$FF8604</c> is: the count of sectors with bit 4, else the hard
///   disk port with bit 3 or the floppy controller without it, whose A0 and A1 are bits 1 and 2. Bit 6 turns the DMA
///   off, bit 7 takes its requests from the floppy controller rather than the hard disk port, and bit 8 has it write to
///   the disk. Bit 1 is also the hard disk port's A1 line. Reading <c>$FF8606</c> gives the status: bit 0 clear for an
///   error, bit 1 set while the count of sectors isn't 0, and bit 2 the data request of the floppy controller or the
///   hard disk port, as bit 7 chooses [1, section 9].
///  </para>
///  <para>
///   A FIFO of 32 bytes is between the disk and memory [1, section 2.3]. Here it moves 16 bytes at a time, as Atari's
///   service manual has a transfer wait for the bus until the 68000 is done with it [2]: a read's go to memory once
///   there are 16, and a write's are taken from memory as the FIFO comes to have none. The count of sectors goes down
///   with every 512 bytes, and at 0 the chip takes no more. Changing the direction bit empties the FIFO and clears the
///   status, and with it, in the model's reading, the count.
///  </para>
///  <para>
///   The documents don't say what sets the error bit; it never comes here. The hard disk port reads as 1s where
///   nothing drives it. TOS 1.00 sends a command's second byte with A1 still low when it looks for a disk to start
///   from, so here A1 low starts a command only while no disk is taking one.
///  </para>
///  <para>
///   References: [1] <em>Engineering Hardware Specification of the Atari ST Computer System</em> (Atari, 7 January
///   1986); [2] <em>520ST and 1040ST Service Manual</em> (Atari), "Direct Memory Access".
///  </para>
/// </remarks>
public sealed class StDma
{
    private const int AddressShift = 1;
    private const int PortAddress = 1 << 1;
    private const int HardDisk = 1 << 3;
    private const int SectorCountSelect = 1 << 4;
    private const int Disabled = 1 << 6;
    private const int FromFloppy = 1 << 7;
    private const int ToDisk = 1 << 8;
    private const int SectorSize = 512;
    private const int DataRegister = 3;
    private const byte NoError = 1;
    private const byte CountNotZero = 2;
    private const byte Requested = 4;

    /// <summary>
    ///  The bytes the chip moves to or from memory at a time.
    /// </summary>
    internal const int BurstSize = 16;

    private readonly StMemoryController _memory;
    private readonly WesternDigitalFloppyDiskController _controller;
    private readonly byte[] _fifo = new byte[BurstSize];
    private readonly List<AcsiHostAdapter> _adapters = [];
    private int _count;
    private int _sectorBytes;

    /// <summary>
    ///  Creates the chip.
    /// </summary>
    /// <param name="memory">The memory controller, which has the DMA's address.</param>
    /// <param name="controller">The floppy disk controller.</param>
    internal StDma(StMemoryController memory, WesternDigitalFloppyDiskController controller)
    {
        _memory = memory;
        _controller = controller;
    }

    /// <summary>
    ///  Gets the mode register, <c>$FF8606</c> written.
    /// </summary>
    public ushort Mode { get; private set; }

    /// <summary>
    ///  Gets the sectors left to move.
    /// </summary>
    public int SectorCount { get; private set; }

    /// <summary>
    ///  Gets the status register, <c>$FF8606</c> read.
    /// </summary>
    public byte Status =>
        (byte)(NoError | (SectorCount != 0 ? CountNotZero : 0) | (IsRequested ? Requested : 0));

    /// <summary>
    ///  Gets the hard disk port's disks.
    /// </summary>
    internal IList<AcsiHostAdapter> Adapters => _adapters;

    /// <summary>
    ///  Gets whether a disk pulls the hard disk port's interrupt request line low.
    /// </summary>
    internal bool PortInterruptRequest
    {
        get
        {
            foreach (AcsiHostAdapter adapter in _adapters)
            {
                if (adapter.InterruptRequest) { return true; }
            }

            return false;
        }
    }

    private bool IsPortTakingCommand
    {
        get
        {
            foreach (AcsiHostAdapter adapter in _adapters)
            {
                if (adapter.IsTakingCommand) { return true; }
            }

            return false;
        }
    }

    private bool IsRequested =>
        (Mode & FromFloppy) != 0 ? _controller.DataRequest : RequestingAdapter is not null;

    // The disk that has or wants a byte: only the one a command was for.
    private AcsiHostAdapter? RequestingAdapter
    {
        get
        {
            foreach (AcsiHostAdapter adapter in _adapters)
            {
                if (adapter.DataRequest) { return adapter; }
            }

            return null;
        }
    }

    private bool IsWriting => (Mode & ToDisk) != 0;

    /// <summary>
    ///  Clears the count and the FIFO, and resets the hard disk port's disks, as the reset line does. The mode keeps
    ///  its value [1, section 2.3].
    /// </summary>
    internal void Reset()
    {
        Clear();
        foreach (AcsiHostAdapter adapter in _adapters) { adapter.Reset(); }
    }

    /// <summary>
    ///  Reads <c>$FF8604</c>.
    /// </summary>
    /// <returns>The byte of the register the mode selects; the count of sectors can only be written.</returns>
    internal byte ReadData()
    {
        if ((Mode & SectorCountSelect) != 0) { return 0xFF; }
        if ((Mode & HardDisk) == 0) { return _controller.Read((Mode >> AddressShift) & 3); }
        byte value = 0xFF;
        foreach (AcsiHostAdapter adapter in _adapters) { value &= adapter.Read() ?? 0xFF; }
        return value;
    }

    /// <summary>
    ///  Reads <c>$FF8604</c> without a read's effects.
    /// </summary>
    /// <returns>The byte.</returns>
    internal byte PeekData()
    {
        if ((Mode & SectorCountSelect) != 0) { return 0xFF; }
        if ((Mode & HardDisk) == 0) { return _controller.Peek((Mode >> AddressShift) & 3); }
        byte value = 0xFF;
        foreach (AcsiHostAdapter adapter in _adapters) { value &= adapter.Peek() ?? 0xFF; }
        return value;
    }

    /// <summary>
    ///  Writes <c>$FF8604</c>.
    /// </summary>
    /// <param name="value">The byte for the register the mode selects.</param>
    internal void WriteData(byte value)
    {
        if ((Mode & SectorCountSelect) != 0)
        {
            SectorCount = value;
            _sectorBytes = 0;
        }
        else if ((Mode & HardDisk) == 0)
        {
            _controller.Write((Mode >> AddressShift) & 3, value);
        }
        else
        {
            bool isFirst = (Mode & PortAddress) == 0 && !IsPortTakingCommand;
            foreach (AcsiHostAdapter adapter in _adapters) { adapter.Write(value, isFirst); }
        }
    }

    /// <summary>
    ///  Writes <c>$FF8606</c>.
    /// </summary>
    /// <param name="value">The mode.</param>
    internal void WriteMode(ushort value)
    {
        bool turns = ((value ^ Mode) & ToDisk) != 0;
        Mode = value;
        if (turns) { Clear(); }
    }

    /// <summary>
    ///  Moves a byte if the floppy controller requests one, and the FIFO's bytes to or from memory if that fills or
    ///  empties it.
    /// </summary>
    /// <returns>Whether memory was used, for <see cref="BurstSize"/> bytes.</returns>
    internal bool Transfer()
    {
        if ((Mode & (Disabled | FromFloppy)) != FromFloppy || SectorCount == 0 || !_controller.DataRequest)
        {
            return false;
        }

        if (IsWriting)
        {
            _controller.Write(DataRegister, Take(out bool filled));
            return filled;
        }

        return Put(_controller.Read(DataRegister));
    }

    /// <summary>
    ///  Moves a byte if a disk on the hard disk port requests one, as <see cref="Transfer"/> does the floppy
    ///  controller's.
    /// </summary>
    /// <param name="usesMemory">Whether memory was used, for <see cref="BurstSize"/> bytes.</param>
    /// <returns>Whether a byte moved.</returns>
    internal bool TransferPort(out bool usesMemory)
    {
        usesMemory = false;
        if ((Mode & (Disabled | FromFloppy)) != 0 || SectorCount == 0 || RequestingAdapter is not { } adapter)
        {
            return false;
        }

        if (IsWriting) { adapter.WriteData(Take(out usesMemory)); }
        else { usesMemory = Put(adapter.ReadData()); }
        return true;
    }

    // Takes the next byte for the disk, and says whether the FIFO had to fill from memory.
    private byte Take(out bool usesMemory)
    {
        usesMemory = _count == 0;
        if (usesMemory) { Fill(); }
        byte value = _fifo[BurstSize - _count--];
        CountByte();
        return value;
    }

    // Puts a byte from the disk in the FIFO, and says whether it emptied into memory.
    private bool Put(byte value)
    {
        _fifo[_count++] = value;
        bool usesMemory = _count == BurstSize;
        if (usesMemory) { Empty(); }
        CountByte();
        return usesMemory;
    }

    private void CountByte()
    {
        if (++_sectorBytes == SectorSize)
        {
            _sectorBytes = 0;
            SectorCount--;
        }
    }

    private void Fill()
    {
        for (int i = 0; i < BurstSize; i += 2)
        {
            ushort word = _memory.FetchDma();
            _fifo[i] = (byte)(word >> 8);
            _fifo[i + 1] = (byte)word;
        }

        _count = BurstSize;
    }

    private void Empty()
    {
        for (int i = 0; i < BurstSize; i += 2) { _memory.StoreDma((ushort)((_fifo[i] << 8) | _fifo[i + 1])); }
        _count = 0;
    }

    private void Clear()
    {
        _count = 0;
        _sectorBytes = 0;
        SectorCount = 0;
    }
}
