// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Machines.AtariST;

/// <summary>
///  The Atari ST's disk DMA chip: the way to the floppy disk controller's registers, and a channel that moves its bytes
///  to and from memory.
/// </summary>
/// <remarks>
///  <para>
///   The mode register at <c>$FF8606</c> says what <c>$FF8604</c> is: the count of sectors with bit 4, else the hard
///   disk port with bit 3 or the floppy controller without it, whose A0 and A1 are bits 1 and 2. Bit 6 turns the DMA
///   off, bit 7 takes its requests from the floppy controller rather than the hard disk port, and bit 8 has it write to
///   the disk. Reading <c>$FF8606</c> gives the status: bit 0 clear for an error, bit 1 set while the count of sectors
///   isn't 0, and bit 2 the controller's data request [1, section 9].
///  </para>
///  <para>
///   A FIFO of 32 bytes is between the disk and memory [1, section 2.3]. Here it moves 16 bytes at a time, as Atari's
///   service manual has a transfer wait for the bus until the 68000 is done with it [2]: a read's go to memory once
///   there are 16, and a write's are taken from memory as the FIFO comes to have none. The count of sectors goes down
///   with every 512 bytes, and at 0 the chip takes no more. Changing the direction bit empties the FIFO and clears the
///   status, and with it, in the model's reading, the count.
///  </para>
///  <para>
///   The documents don't say what sets the error bit; it never comes here. Nothing is on the hard disk port, which
///   reads as 1s.
///  </para>
///  <para>
///   References: [1] <em>Engineering Hardware Specification of the Atari ST Computer System</em> (Atari, 7 January
///   1986); [2] <em>520ST and 1040ST Service Manual</em> (Atari), "Direct Memory Access".
///  </para>
/// </remarks>
public sealed class StDma
{
    private const int AddressShift = 1;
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
        (byte)(NoError | (SectorCount != 0 ? CountNotZero : 0) | (_controller.DataRequest ? Requested : 0));

    private bool IsWriting => (Mode & ToDisk) != 0;

    /// <summary>
    ///  Clears the count and the FIFO, as the reset line does. The mode keeps its value [1, section 2.3].
    /// </summary>
    internal void Reset() => Clear();

    /// <summary>
    ///  Reads <c>$FF8604</c>.
    /// </summary>
    /// <returns>The byte of the register the mode selects; the count of sectors can only be written.</returns>
    internal byte ReadData() => (Mode & (SectorCountSelect | HardDisk)) == 0
        ? _controller.Read((Mode >> AddressShift) & 3)
        : (byte)0xFF;

    /// <summary>
    ///  Reads <c>$FF8604</c> without a read's effects.
    /// </summary>
    /// <returns>The byte.</returns>
    internal byte PeekData() => (Mode & (SectorCountSelect | HardDisk)) == 0
        ? _controller.Peek((Mode >> AddressShift) & 3)
        : (byte)0xFF;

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

        bool usesMemory = false;
        if (IsWriting)
        {
            if (_count == 0)
            {
                Fill();
                usesMemory = true;
            }

            _controller.Write(DataRegister, _fifo[BurstSize - _count--]);
        }
        else
        {
            _fifo[_count++] = _controller.Read(DataRegister);
            if (_count == BurstSize)
            {
                Empty();
                usesMemory = true;
            }
        }

        if (++_sectorBytes == SectorSize)
        {
            _sectorBytes = 0;
            SectorCount--;
        }

        return usesMemory;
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
