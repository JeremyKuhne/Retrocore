// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Alto;
using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Alto;

/// <summary>
///  The Alto II's disk controller: the hardware under the disk sector task (KSEC) and disk word task (KWD), for up
///  to two Diablo Model 31 drives or one Model 44.
/// </summary>
/// <remarks>
///  <para>
///   From the <i>Alto Hardware Manual</i> (May 1979), section 6.1's tables of the tasks' F1, F2 and bus functions,
///   and the disk control board's schematics (drawing 216389H, sheets 10-18). The board's crystal is 3,330 kHz for
///   the Model 31 and 5,000 kHz for the Model 44, and is halved for the bit clock ("Data Handling", sheet 14): a bit
///   cell is 600.6 ns or 400 ns, a sector 5,550 or 5,500 cells (<see cref="DiabloModel"/>). Time is kept exactly, in
///   units of 1/33,300 µs: a 170 ns processor cycle is 5,661 and a bit cell 20,000 or 13,320.
///  </para>
///  <para>
///   <b>Sectors</b> ("Sector, Error Wakeups", sheet 16). Each sector mark wakes KSEC until it blocks, and starts a
///   one-shot of about 86 µs (30 kΩ, 0.01 µF) that holds the word timing's bit counter clear (SECLATE); if KSEC is
///   still awake when it ends, the late latch is set (SEQERR, sheet 17). The drive's sector counter
///   (<see cref="Sector"/>) is KSTAT[0-3]. A drive that isn't ready (no pack) has no sector marks; instead the not
///   ready latch wakes KSEC (ERRWAKE) from the time a one-shot of about 2 ms (15 kΩ, 0.47 µF) started by the last
///   CLRSTAT has run until the next CLRSTAT, which ROM0's KSEC gives with no command, at a seek, and at reset and
///   after an error. A ready drive holds that one-shot clear, so the latch then wakes KSEC at once, and so does
///   selecting a drive that isn't ready next.
///  </para>
///  <para>
///   <b>Words</b> ("Word Timing", sheet 12). A 4-bit counter (74161) counts bit cells and signals a word (WDDONE) as
///   it counts into 15. With KCOM's WFFO 0 it is held at 15 until a 1 bit is read, so the word after a record's
///   preamble starts at the bit after its 1 bit. Each word wakes KWD, while KCOM's WDINHIB is 0, until KWD blocks; a
///   word that comes while KWD is still awake sets the late latch. A held counter's load doesn't signal a word: the
///   microcode needs that, since it changes WFFO to 0 between a wakeup and its wait for the next word. At each word
///   the shift register's 16 bits become the input KDATA (reading), or the output KDATA is loaded into it to be
///   written high-order bit first (writing). WDINIT is set while WDINHIB is 1 and cleared when KWD blocks; while it
///   is set, every one of the board's F2s in KWD ORs 37B into NEXT ("Address Modifiers", sheet 15: WDINIT AND
///   WDTSKACT gates NEXT[5-9] with F2[0]), not INIT alone. ROM0 needs that: KWD's reset address, 16B, starts a record
///   with RWC, and its first wakeup must go to the start of a sector instead.
///  </para>
///  <para>
///   <b>Records.</b> KADR&lt;- loads the three records' actions (C[8-13]), the no-transfer bit (C[14]), and the head
///   and drive from KDATA[13] and KDATA[14] (sheets 10 and 18; ROM0 has already XORed C[15] into KDATA[14]);
///   INCRECNO steps to the next record. The disk is read or written while transfers are on (KCOM's XFEROFF 0), no
///   fatal error is latched and KSEC isn't awake (sheet 14's gate 41 into WRTGATE and RDGATE): written when the
///   current record's action is a write, read otherwise.
///  </para>
///  <para>
///   <b>Status</b> ("Status", sheet 11). KSTAT is the sector number; bits 4-7, undriven, read 1; S[8] seek failed
///   (the Logical Address Interlock latch, sheet 13); S[9] the drive isn't Ready to Seek, Read or Write (SRWRDY,
///   the line SWRNRDY tests: seeking, or not File Ready); S[10] the not ready latch; S[11] the
///   late latch; S[12], S[14] and S[15] as KSTAT&lt;- last loaded them. S[13], the checksum error, is a flip-flop
///   that KSTAT&lt;- sets when BUS[13] is 0 and CLRSTAT clears (44, sheet 11): ROM0 loads KSTAT&lt;- 0 after a
///   checksum mismatch and 4 at a sector's normal end, so section 6.1's "BUS[13] is ORed into KSTAT[13]" works on the
///   bit as the bus carries it, low true. CLRSTAT also clears the seek failed, not ready and late latches; any of
///   them is a fatal error (KFER, NFER).
///  </para>
///  <para>
///   <b>Seeks</b> (sheet 13). STROBE, with KCOM's SENDADR 1, sends KDATA[4-12] as the cylinder and KDATA[15] as
///   restore to the selected drive; the strobe stays on (STROBON) until the drive acknowledges, at least 22.5 µs
///   on the Model 31 (the Address Acknowledge of Diablo's <i>Series 30</i> manual), taken here as 133 cycles. The
///   Model 44 acknowledges 500 ns after the strobe (its <i>Series 40</i> manual, section 4.2), but the strobe stays on
///   133 cycles for it too.
///  </para>
///  <para>
///   Two readings of the schematics, the checksum flip-flop's polarity and WDINIT's reach over all the F2s, follow
///   MAME's <c>src/devices/cpu/alto2/a2disk.cpp</c> (BSD-3-Clause, Juergen Buchmueller; THIRD-PARTY-NOTICES entry
///   24), read after this design booted only as far as those two points allowed.
///  </para>
/// </remarks>
public sealed class AltoDiskController
{
    /// <summary>
    ///  The nanoseconds in a processor cycle.
    /// </summary>
    public const int NanosecondsPerCycle = 170;

    /// <summary>
    ///  The drives a controller has.
    /// </summary>
    public const int DriveCount = 2;

    private const long UnitsPerCycle = 5_661;
    private const long ErrorWakeCycles = 2_000_000 / NanosecondsPerCycle;
    private const int StrobeCycles = 133;

    // F1 functions (section 6.1).
    private const int StrobeFunction = 0x9;
    private const int LoadStatusFunction = 0xA;
    private const int NextRecordFunction = 0xB;
    private const int ClearStatusFunction = 0xC;
    private const int LoadCommandFunction = 0xD;
    private const int LoadAddressFunction = 0xE;
    private const int LoadDataFunction = 0xF;

    // F2 functions.
    private const int InitFunction = 0x8;
    private const int ReadWriteCheckFunction = 0x9;
    private const int RecordNumberFunction = 0xA;
    private const int TransferDataFunction = 0xB;
    private const int NotReadyFunction = 0xC;
    private const int NoFatalErrorFunction = 0xD;
    private const int StrobeOnFunction = 0xE;

    // MAP (section 6.1, RECNO).
    private static readonly int[] s_recordMap = [0, 2, 3, 1];

    private DiabloArm[] _arms;
    private long _units;
    private int _cell;

    private bool _transfersOff = true;
    private bool _wordsInhibited = true;
    private bool _sendAddress;
    private bool _waitForOne;

    private int _actions;
    private bool _seekOnly;
    private int _head;
    private int _drive;
    private int _record;

    private ushort _dataOut;
    private ushort _dataIn;
    private int _shift;
    private int _counter;

    private bool _sectorWake = true;
    private bool _wordWake;
    private bool _wordInit = true;

    private int _status;
    private bool _checksumError;
    private bool _seekFailed;
    private bool _notReady;
    private bool _late;
    private long _sinceClearStatus;
    private int _strobeCycles;

    /// <summary>
    ///  Creates the controller, with its two drives empty.
    /// </summary>
    /// <param name="model">
    ///  The drives' model, or <see langword="null"/> for the packs' model: a pack of the other one, put in with no other
    ///  pack in the drives, changes them to its own. They start as Model 31s.
    /// </param>
    public AltoDiskController(DiabloModel? model = null)
    {
        FollowsPacks = model is null;
        Model = model ?? DiabloModel.Model31;
        _arms = Arms(Model);
        Drives = [new(this, 0), new(this, 1)];
    }

    /// <summary>
    ///  The drives' model.
    /// </summary>
    public DiabloModel Model { get; private set; }

    /// <summary>
    ///  The drives, or the removable and the fixed pack of a Model 44.
    /// </summary>
    public DiabloDrive[] Drives { get; }

    /// <summary>
    ///  The sector under the heads.
    /// </summary>
    public int Sector { get; private set; }

    /// <summary>
    ///  The bit cell under the heads, from the sector's mark.
    /// </summary>
    public int Cell => _cell;

    /// <summary>
    ///  The drive KADR&lt;- selected.
    /// </summary>
    public DiabloDrive SelectedDrive => Drives[_drive];

    /// <summary>
    ///  The disk tasks' wakeups, by task number.
    /// </summary>
    public ushort Wakeups
    {
        get
        {
            int sector = _sectorWake ? 1 << AltoTasks.DiskSector : 0;
            int word = _wordWake ? 1 << AltoTasks.DiskWord : 0;
            return (ushort)(sector | word);
        }
    }

    /// <summary>
    ///  The status register as <c>&lt;-KSTAT</c> reads it.
    /// </summary>
    public ushort Status
    {
        get
        {
            int status = (Sector << 12) | 0x0F00 | _status;
            if (_seekFailed)
            {
                status |= 0x0080;
            }

            if (!SelectedDrive.ReadyToSeekReadWrite)
            {
                status |= 0x0040;
            }

            if (_notReady)
            {
                status |= 0x0020;
            }

            if (_late)
            {
                status |= 0x0010;
            }

            if (_checksumError)
            {
                status |= 0x0004;
            }

            return (ushort)status;
        }
    }

    /// <summary>
    ///  The head <c>KADR&lt;-</c> selected, 0 or 1.
    /// </summary>
    public int Head => _head;

    private bool FatalError => _seekFailed || _notReady || _late;

    private int Action => _record < 3 ? (_actions >> (4 - (2 * _record))) & 3 : 0;

    private bool Writing => Action >= 2;

    /// <summary>
    ///  What a drive's heads are doing: seeking while its arm settles, and, on the selected drive, reading or writing
    ///  while the controller's transfer gate is open (a write to a write-protected pack shows as writing too).
    /// </summary>
    /// <param name="drive">The drive.</param>
    /// <returns>The activity.</returns>
    internal DeviceActivity ActivityOf(DiabloDrive drive)
    {
        if (drive.Seeking)
        {
            return DeviceActivity.Seeking;
        }

        if (drive != SelectedDrive || !drive.Ready || _transfersOff || FatalError || _sectorWake)
        {
            return DeviceActivity.Idle;
        }

        return Writing ? DeviceActivity.Writing : DeviceActivity.Reading;
    }

    /// <summary>
    ///  Whether the drives' model is the packs' rather than a given one.
    /// </summary>
    internal bool FollowsPacks { get; }

    /// <summary>
    ///  Gets a drive's arm, which a Model 44's two packs share.
    /// </summary>
    /// <param name="drive">The drive's number.</param>
    /// <returns>The arm.</returns>
    internal DiabloArm ArmOf(int drive) => _arms[Math.Min(drive, _arms.Length - 1)];

    /// <summary>
    ///  Gets whether a drive takes a model's packs: they are the drives' own, or the drives may change to it because they
    ///  follow the packs and the other one is empty.
    /// </summary>
    /// <param name="drive">The drive.</param>
    /// <param name="model">The model.</param>
    /// <returns>Whether it does.</returns>
    internal bool Takes(DiabloDrive drive, DiabloModel model) =>
        model == Model || (FollowsPacks && Drives[1 - drive.Number].Pack is null);

    /// <summary>
    ///  Changes the drives to a model, their arms on cylinder 0 at the next sector's mark, unless they are that model
    ///  already.
    /// </summary>
    /// <param name="model">The model.</param>
    internal void Use(DiabloModel model)
    {
        if (model == Model)
        {
            return;
        }

        Model = model;
        _arms = Arms(model);
        _units = 0;
        _cell = 0;
        Sector = (Sector + 1) % DiabloPack.Sectors;
        _sectorWake = true;
    }

    private static DiabloArm[] Arms(DiabloModel model) =>
        model == DiabloModel.Model44 ? [new(model)] : [new(model), new(model)];

    /// <summary>
    ///  Resets what the boot resets: sheet 16's RESET sets the sector task's wakeup, so KSEC runs its reset code
    ///  (clearing KBLK and forgetting the arm's address) before the emulator's boot code points KBLK at its command.
    /// </summary>
    public void Reset() => _sectorWake = true;

    /// <summary>
    ///  Runs the controller and the drives for one processor cycle.
    /// </summary>
    public void Step()
    {
        foreach (DiabloArm arm in _arms)
        {
            arm.Step();
        }

        if (_strobeCycles > 0)
        {
            _strobeCycles--;
        }

        DiabloDrive selected = SelectedDrive;
        if (!selected.Ready)
        {
            _notReady = true;
            if (++_sinceClearStatus >= ErrorWakeCycles)
            {
                _sectorWake = true;
            }

            return;
        }

        // A ready drive holds sheet 16's one-shot clear: a latch left by the other drive wakes KSEC at once, as does a
        // drive that then isn't ready.
        _sectorWake |= _notReady;
        _sinceClearStatus = ErrorWakeCycles;
        _units += UnitsPerCycle;
        while (_units >= Model.UnitsPerBit)
        {
            _units -= Model.UnitsPerBit;
            BitCell(selected);
        }
    }

    /// <summary>
    ///  The bus as the disk tasks' bus sources drive it.
    /// </summary>
    /// <param name="functions">The instruction's task and functions.</param>
    /// <returns>KSTAT for BS 3, the input KDATA for BS 4, otherwise all ones.</returns>
    public ushort ReadBus(in AltoTaskFunctions functions) => functions.BusSource switch
    {
        AltoBusSource.TaskSpecific3 => Status,
        AltoBusSource.TaskSpecific4 => _dataIn,
        _ => 0xFFFF,
    };

    /// <summary>
    ///  The bits the disk tasks' F2 functions OR into NEXT.
    /// </summary>
    /// <param name="functions">The instruction's task and functions.</param>
    /// <returns>The bits to OR into NEXT.</returns>
    public int NextModifier(in AltoTaskFunctions functions)
    {
        // Sheet 15: WDINIT with KWD running ORs 37B into NEXT[5-9] at any of the board's F2s (F2[0] set), not only
        // at INIT as section 6.1's table lists it; ROM0 relies on it, since KWD's reset address 16B starts a record
        // with RWC.
        int init = functions.Function2 >= InitFunction && _wordInit && functions.Task == AltoTasks.DiskWord ? 0x1F : 0;
        return init | Modifier(functions.Function2);
    }

    private int Modifier(int function2) => function2 switch
    {
        ReadWriteCheckFunction => Action switch { >= 2 => 3, 1 => 2, _ => 0 },
        RecordNumberFunction => s_recordMap[_record & 3],
        TransferDataFunction => _seekOnly ? 0 : 1,
        NotReadyFunction => SelectedDrive.ReadyToSeekReadWrite ? 0 : 1,
        NoFatalErrorFunction => FatalError ? 0 : 1,
        StrobeOnFunction => _strobeCycles > 0 ? 1 : 0,
        _ => 0,
    };

    /// <summary>
    ///  Carries out the disk tasks' F1 functions and BLOCK.
    /// </summary>
    /// <param name="functions">The instruction's task and functions.</param>
    /// <param name="bus">The bus.</param>
    public void Execute(in AltoTaskFunctions functions, ushort bus)
    {
        if (functions.Function1 == AltoFunction1.Block)
        {
            if (functions.Task == AltoTasks.DiskSector)
            {
                _sectorWake = false;
            }
            else
            {
                _wordWake = false;
                _wordInit = false;
            }

            return;
        }

        switch (functions.Function1)
        {
            case LoadDataFunction:
                _dataOut = bus;
                break;
            case LoadAddressFunction:
                _actions = (bus >> 2) & 0x3F;
                _seekOnly = (bus & 0x0002) != 0;
                _head = (_dataOut >> 2) & 1;
                _drive = (_dataOut >> 1) & 1;
                _record = 0;
                break;
            case LoadCommandFunction:
                _transfersOff = (bus & 0x4000) != 0;
                _wordsInhibited = (bus & 0x2000) != 0;
                _sendAddress = (bus & 0x0400) != 0;
                _waitForOne = (bus & 0x0800) == 0;
                if (_wordsInhibited)
                {
                    _wordWake = false;
                    _wordInit = true;
                }

                break;
            case ClearStatusFunction:
                _seekFailed = false;
                _notReady = !SelectedDrive.Ready;
                _late = false;
                _checksumError = false;
                _sinceClearStatus = 0;
                break;
            case NextRecordFunction:
                _record++;
                break;
            case LoadStatusFunction:
                _status = bus & 0x000B;
                _checksumError |= (bus & 0x0004) == 0;
                break;
            case StrobeFunction:
                if (_sendAddress)
                {
                    _strobeCycles = StrobeCycles;
                    if (!SelectedDrive.Seek((_dataOut >> 3) & 0x1FF, (_dataOut & 1) != 0))
                    {
                        _seekFailed = true;
                    }
                }

                break;
        }
    }

    private void BitCell(DiabloDrive drive)
    {
        if (++_cell == Model.SectorBits)
        {
            _cell = 0;
            Sector = (Sector + 1) % DiabloPack.Sectors;
            _sectorWake = true;
        }

        if (_cell == Model.SectorLateBits && _sectorWake)
        {
            _late = true;
        }

        // The data: the cell is read into the shift register, or written from it.
        bool gate = !_transfersOff && !FatalError && !_sectorWake;
        bool writing = gate && Writing;
        int bit = 0;
        if (gate)
        {
            // A Model 44 has two cylinders past the pack's, which hold nothing.
            DiabloPack? pack = drive.Seeking || drive.Cylinder >= Model.Cylinders ? null : drive.Pack;
            if (writing)
            {
                bit = (_shift >> 15) & 1;
                pack?.Write(DiabloPack.Index(drive.Cylinder, _head, Sector), _cell, bit);
                _shift = (_shift << 1) & 0xFFFF;
            }
            else
            {
                if (pack is not null)
                {
                    bit = pack.Track(DiabloPack.Index(drive.Cylinder, _head, Sector))[_cell];
                }

                _shift = ((_shift << 1) | bit) & 0xFFFF;
            }
        }
        else
        {
            _shift = (_shift << 1) & 0xFFFF;
        }

        // The word timing.
        if (_cell < Model.SectorLateBits)
        {
            _counter = 0;
        }
        else if (_waitForOne)
        {
            _counter = 15;
        }
        else if (++_counter == 15)
        {
            Word();
        }
        else
        {
            _counter &= 15;
        }

        if (_waitForOne && !writing && bit == 1)
        {
            _waitForOne = false;
        }
    }

    private void Word()
    {
        if (Writing)
        {
            _shift = _dataOut;
        }
        else
        {
            _dataIn = (ushort)_shift;
        }

        if (_wordsInhibited)
        {
            return;
        }

        if (_wordWake)
        {
            _late = true;
        }

        _wordWake = true;
    }
}
