// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Alto;
using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Alto;

/// <summary>
///  The Trident disk controller (TriCon): the hardware under two microcode tasks, 3 for output and 17B for input, for up
///  to eight Century Data T-80 and T-300 drives.
/// </summary>
/// <remarks>
///  <para>
///   From R. D. Bates's <i>Trident disk for the Alto</i> (November 24, 1979) and the board's schematics (drawing 216468J,
///   October 1979, sheets 7-17). ROM0 has no microcode for it: the programs that use it load their own into the control
///   RAM. It moves whole words: a bit is 103.3 ns, a word 1.65 µs, a sector 17,920 bits (<see cref="TridentTrack"/>) and a
///   turn 161,280.
///  </para>
///  <para>
///   <b>Running</b> ("Alto Interface", sheet 7). The emulator's <c>SIO</c> with bit 10 sets RunEnable, and ends the
///   output task's pause; with bit 11 it clears it, as the boot button does. While it is off, both tasks' functions do
///   nothing, the output FIFO and the lines to the drive are clear, and so are the errors and the input FIFO, which
///   the clear function (F2 = 16B) also clears.
///  </para>
///  <para>
///   <b>Output</b> ("Output Buffer Control", sheet 10). The tasks put words in a 16-word FIFO, each marked as a control
///   word (F2 = 12B) or a data word (13B), and the board takes them one at a time through a register. The output task is
///   awake while 4 more words fit, unless it has paused until the next sector pulse (14B) or until the FIFO is empty
///   (17B). A word is stored wherever the address counter is, so more than 15 at once are lost.
///  </para>
///  <para>
///   <b>Control words</b> ("Word &amp; Tag Timing", sheet 8, and "Disk Control Output", sheet 16). Bit 0 stops the bit
///   counter until the next sector pulse. Bits 1-3 say what bits 4-15 are for: 7 the drive, 5 the cylinder, 3 the head and
///   1 the control lines, whose bits 8 and 9 are write and read (the sheet's decoder, 40A, has its outputs' names in the
///   other order from their pins, and the pins are right). The word after a read or a write is the block's count.
///  </para>
///  <para>
///   <b>Blocks</b> ("Timing PROM &amp; Counters", sheet 9). A word counter waits for the delay that a PROM gives, then
///   counts the block's words, then the error code's. A write sends the FIFO's data words, the first of which holds the 1
///   bit that ends the preamble; a read starts its words at that bit, compares them with the FIFO's data words while there
///   are any, and gives the input FIFO every word it reads, the block's error code, and the code's two remainders.
///  </para>
///  <para>
///   No dump of the PROMs is known. The FIFOs' two are made from the manual's section 7, that a task is woken for 4
///   words. The delays are made from the "words lost" in its section 5: 32 for a sector's first block and 14 for a later
///   one, of which the sheets account for all but 24 and 7 (<see cref="FirstWriteDelay"/>,
///   <see cref="LaterWriteDelay"/>). A read's are shorter, so that it starts in the preamble; the manual doesn't give
///   them.
///  </para>
///  <para>
///   <b>Status</b> ("Disk Status &amp; Data Input", sheet 17). Bits 12-15 are the sector count, which the index pulse
///   clears. It is read as a sector starts, by microcode that then waits for the next one, so the manual calls it the
///   count of the next sector, and a header's sector number is one less than its place from the index pulse.
///  </para>
///  <para>
///   The board has a place for one drive, and the Trident multiplexer (drawing 216621) gives it eight; the multiplexer is
///   always fitted here. A drive number with bit 12 selects none, and stopping the controller selects drive 0 ("Sector
///   Counters", its sheet 9). All the drives turn together.
///  </para>
/// </remarks>
public sealed class TridentController
{
    /// <summary>
    ///  The most drives a controller has, with the multiplexer.
    /// </summary>
    public const int MostDrives = 8;

    /// <summary>
    ///  The words from a write's control word to its count, in a sector's first block.
    /// </summary>
    internal const int FirstWriteDelay = 24;

    /// <summary>
    ///  The words from a write's control word to its count, in a later block.
    /// </summary>
    internal const int LaterWriteDelay = 7;

    /// <summary>
    ///  The words from a read's control word to its count, in a sector's first block.
    /// </summary>
    internal const int FirstReadDelay = 16;

    /// <summary>
    ///  The words from a read's control word to its count, in a later block.
    /// </summary>
    internal const int LaterReadDelay = 4;

    // The words after any other control word, for its strobe; and the words of the error code, for a write with one of
    // zeros after them.
    private const int TagDelay = 1;
    private const int WriteCodeWords = 3;
    private const int ReadCodeWords = 2;

    // Time is kept in millionths of a bit cell: 161,280 cells in a sixtieth of a second.
    private const long UnitsPerCell = 1_000_000;
    private const long UnitsPerCycle = 1_645_056;
    private const long UnitsPerSector = TridentTrack.Cells * UnitsPerCell;

    private const int FifoWords = 16;
    private const int WakeWords = 4;

    // SIO's bits.
    private const int StartBit = 0x0020;
    private const int StopBit = 0x0010;

    // F2 functions (sheet 7), of either task.
    private const int StatusFunction = 0x8;
    private const int StatusFunction2 = 0x9;
    private const int ControlWordFunction = 0xA;
    private const int DataWordFunction = 0xB;
    private const int PauseFunction = 0xC;
    private const int PauseFunction2 = 0xD;
    private const int ClearErrorsFunction = 0xE;
    private const int WaitForEmptyFunction = 0xF;

    // A control word's bits.
    private const int WaitForSectorBit = 0x8000;
    private const int WriteBit = 0x0080;
    private const int ReadBit = 0x0040;

    // The word counter's bits (sheet 9): the error code's words, the block's, and the count.
    private const int CodeShift = 0x8000;
    private const int DataShift = 0x4000;
    private const int CountMask = 0x3FFF;

    // The clock stops for 1 us at the start of a read's words, which hides the preamble's first cells.
    private const int InhibitCells = 10;

    private readonly (ushort Word, bool Control)[] _output = new (ushort, bool)[FifoWords];
    private readonly ushort[] _input = new ushort[FifoWords];

    private long _units;
    private long _edge = 16;
    private bool _hunting;

    private bool _running;
    private bool _paused = true;
    private bool _waitingForEmpty;
    private bool _wakeOutput;
    private bool _wakeInput;

    private int _outputWrite;
    private int _outputRead;
    private (ushort Word, bool Control)? _outputRegister;

    private int _inputWrite;
    private int _inputRead;
    private ushort? _inputPending;
    private ushort _busRegister;
    private bool _busRegisterFull;

    private int _counter;
    private TridentTag _tag;
    private int _lines;
    private bool _strobe;
    private bool _laterBlock;
    private int _shift;
    private TridentErrorCode _code;
    private uint _codeWords;

    private bool _sectorOverflow;
    private bool _writeLate;
    private bool _readLate;
    private bool _compareError;

    /// <summary>
    ///  Creates the controller, with its drives empty.
    /// </summary>
    /// <param name="drives">The drives it has, 1 to 8.</param>
    public TridentController(int drives)
    {
        ArgumentOutOfRangeException.ThrowIfLessThan(drives, 1);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(drives, MostDrives);
        Drives = new TridentDrive[drives];
        for (int number = 0; number < drives; number++)
        {
            Drives[number] = new(this, number);
        }

        SelectedDrive = Drives[0];
    }

    /// <summary>
    ///  Gets the drives.
    /// </summary>
    public TridentDrive[] Drives { get; }

    /// <summary>
    ///  Gets the sector under the heads, from the index pulse.
    /// </summary>
    public int Sector { get; private set; }

    /// <summary>
    ///  Gets the drive the last drive control word selected, or <see langword="null"/> if there is none of that number.
    /// </summary>
    public TridentDrive? SelectedDrive { get; private set; }

    /// <summary>
    ///  Gets the controller's tasks' wakeups, by task number.
    /// </summary>
    public ushort Wakeups { get; private set; }

    /// <summary>
    ///  Gets the status word (section 4's <c>KBLK+3</c>).
    /// </summary>
    public ushort Status
    {
        get
        {
            // Without a drive, the lines' terminators make it not selected, not on line and not ready.
            int status = SelectedDrive?.Status ?? TridentDrive.Missing;
            status |= _sectorOverflow ? 0x0200 : 0;
            status |= _writeLate ? 0x0100 : 0;
            status |= _readLate ? 0x0080 : 0;
            status |= _compareError ? 0x0040 : 0;
            return (ushort)(status | Sector);
        }
    }

    private bool Reading => _tag == TridentTag.Control && (_lines & ReadBit) != 0;

    private bool Writing => _tag == TridentTag.Control && (_lines & WriteBit) != 0;

    private int OutputCount => (_outputWrite - _outputRead) & (FifoWords - 1);

    private int InputCount => (_inputWrite - _inputRead) & (FifoWords - 1);

    private long Cell => _units / UnitsPerCell;

    /// <summary>
    ///  Gets what the timing PROM gives for the word counter to reach (54A, sheet 9).
    /// </summary>
    private int Target
    {
        get
        {
            if ((_counter & CodeShift) != 0)
            {
                return Writing ? WriteCodeWords : ReadCodeWords;
            }

            return Writing
                ? _laterBlock ? LaterWriteDelay : FirstWriteDelay
                : Reading ? _laterBlock ? LaterReadDelay : FirstReadDelay : TagDelay;
        }
    }

    /// <summary>
    ///  Gets whether the counter is at its target, so the board takes the next word from the FIFO (READ'CONT, sheet 9).
    /// </summary>
    private bool TakesNext => (_counter & DataShift) == 0 && (_counter & 0x1F) == Target;

    /// <summary>
    ///  What a drive's heads are doing.
    /// </summary>
    /// <param name="drive">The drive.</param>
    /// <returns>The activity.</returns>
    internal DeviceActivity ActivityOf(TridentDrive drive)
    {
        if (drive.Seeking)
        {
            return DeviceActivity.Seeking;
        }

        if (drive != SelectedDrive || !drive.Ready || (!Reading && !Writing))
        {
            return DeviceActivity.Idle;
        }

        return Writing ? DeviceActivity.Writing : DeviceActivity.Reading;
    }

    /// <summary>
    ///  Stops the controller, as the boot button does; the drives stay as they are.
    /// </summary>
    public void Reset()
    {
        Stop();
        Wakeups = 0;
        _wakeOutput = false;
        _wakeInput = false;
    }

    /// <summary>
    ///  Carries out the emulator's <c>SIO</c>.
    /// </summary>
    /// <param name="bus">The bus.</param>
    public void StartIo(ushort bus)
    {
        if ((bus & StartBit) != 0)
        {
            _running = true;
            _paused = false;
        }
        else if ((bus & StopBit) != 0)
        {
            Stop();
        }
    }

    /// <summary>
    ///  What the controller puts on the bus.
    /// </summary>
    /// <param name="functions">The instruction's functions.</param>
    /// <returns>The word, or all ones.</returns>
    public ushort ReadBus(in AltoTaskFunctions functions)
    {
        if (ReadsInput(functions))
        {
            return _busRegister;
        }

        return _running && functions.Function2 is StatusFunction or StatusFunction2 ? Status : (ushort)0xFFFF;
    }

    /// <summary>
    ///  Carries out an instruction's functions.
    /// </summary>
    /// <param name="functions">The functions.</param>
    /// <param name="bus">The bus.</param>
    public void Execute(in AltoTaskFunctions functions, ushort bus)
    {
        if (ReadsInput(functions))
        {
            _busRegisterFull = false;
        }

        if (!_running)
        {
            return;
        }

        switch (functions.Function2)
        {
            case ControlWordFunction:
            case DataWordFunction:
                _output[_outputWrite] = (bus, functions.Function2 == ControlWordFunction);
                _outputWrite = (_outputWrite + 1) & (FifoWords - 1);
                break;
            case PauseFunction:
            case PauseFunction2:
                _paused = true;
                break;
            case ClearErrorsFunction:
                ClearErrors();
                break;
            case WaitForEmptyFunction:
                _waitingForEmpty = true;
                break;
        }
    }

    /// <summary>
    ///  Runs the controller and its drives for one processor cycle.
    /// </summary>
    public void Step()
    {
        foreach (TridentDrive drive in Drives)
        {
            drive.Step();
        }

        _units += UnitsPerCycle;
        while (true)
        {
            // The next word's edge, if it comes before the sector's end.
            if (_edge >= 0 && _edge < TridentTrack.Cells && _edge * UnitsPerCell <= _units)
            {
                WordEdge();
            }
            else if (_units >= UnitsPerSector)
            {
                _units -= UnitsPerSector;
                NextSector();
            }
            else
            {
                break;
            }
        }

        MoveFifos();

        // The wakeups are clocked once more on their way to the processor (92, sheet 10).
        Wakeups = (ushort)((_wakeOutput ? 1 << AltoTasks.TridentOutput : 0) | (_wakeInput ? 1 << AltoTasks.TridentInput : 0));
        _waitingForEmpty &= OutputCount != 0;
        _wakeOutput = !_paused && !_waitingForEmpty && OutputCount < FifoWords - WakeWords;
        _wakeInput = InputCount + (_busRegisterFull ? 1 : 0) >= WakeWords;
    }

    private static bool ReadsInput(in AltoTaskFunctions functions) =>
        functions.Task == AltoTasks.TridentInput
            && functions.BusSource == AltoBusSource.None
            && functions.Function2 == AltoFunction2.StoreMemoryData;

    private void Stop()
    {
        _running = false;
        _paused = true;
        _waitingForEmpty = false;
        _outputWrite = 0;
        _outputRead = 0;
        _lines = 0;
        _strobe = false;
        SelectedDrive = Drives[0];
        ClearErrors();
        if (_hunting)
        {
            // The input shift register then sees ones, which end the wait for a block's.
            _hunting = false;
            _edge = Cell + 16;
        }
    }

    private void ClearErrors()
    {
        _sectorOverflow = false;
        _writeLate = false;
        _readLate = false;
        _compareError = false;
        _inputWrite = 0;
        _inputRead = 0;
        _busRegisterFull = false;
    }

    // The FIFOs' ends, which the processor's clock moves (sheets 10 and 12).
    private void MoveFifos()
    {
        if (_outputRegister is null && OutputCount != 0)
        {
            _outputRegister = _output[_outputRead];
            _outputRead = (_outputRead + 1) & (FifoWords - 1);
        }

        if (!_busRegisterFull && InputCount != 0)
        {
            _busRegister = _input[_inputRead];
            _inputRead = (_inputRead + 1) & (FifoWords - 1);
            _busRegisterFull = true;
        }
        else if (_inputPending is { } word && InputCount < FifoWords - 1)
        {
            _input[_inputWrite] = word;
            _inputWrite = (_inputWrite + 1) & (FifoWords - 1);
            _inputPending = null;
        }
    }

    private void NextSector()
    {
        // The word that is in progress goes on into the next sector.
        if (_edge >= 0)
        {
            _edge -= TridentTrack.Cells;
        }

        Sector = (Sector + 1) % TridentModel.Sectors;
        if (SelectedDrive is not { Ready: true })
        {
            return;
        }

        _paused = !_running;
        _laterBlock = false;
        _sectorOverflow |= Writing;
        if (_hunting)
        {
            Hunt(0);
        }
        else if (_edge < 0)
        {
            _edge = 16;
            Strobe();
        }
    }

    /// <summary>
    ///  The end of one word and the start of the next (the bit counter's carry, sheet 8).
    /// </summary>
    private void WordEdge()
    {
        int cell = (int)_edge;
        _edge += 16;
        bool dataShift = (_counter & DataShift) != 0;
        bool codeShift = (_counter & CodeShift) != 0;
        bool takes = TakesNext;
        int? control = takes && _outputRegister is { Control: true } next ? next.Word : null;
        if (dataShift)
        {
            EndDataWord(cell);
        }
        else if (codeShift && Reading && control is null)
        {
            LoadInput(NextCodeWord());
        }

        if (control is { } word)
        {
            _counter = 0;
            TakeControlWord(word);
            _outputRegister = null;
        }
        else if (!takes)
        {
            _counter = (_counter + 1) & 0xFFFF;
            if (dataShift && (_counter & DataShift) == 0)
            {
                _codeWords = Writing ? _code.Written : _code.Read;
            }
        }
        else
        {
            bool block = (_counter & CodeShift) == 0 && (Reading || Writing);
            if (block)
            {
                // The count is loaded complemented under the block's bit, so its overflow ends the block; with no word
                // to take, the clear register's zeros are.
                _counter = DataShift | (~(_outputRegister?.Word ?? 0) & CountMask);
                _code = default;
                _shift = 0;
                if (Reading)
                {
                    Hunt(cell + InhibitCells);
                }
            }

            _outputRegister = null;
        }

        if (Writing)
        {
            WriteWord(cell);
        }
    }

    // The end of a word while the block's words shift (DATA'SH, sheets 8, 10 and 14).
    private void EndDataWord(int cell)
    {
        _writeLate |= _tag == TridentTag.Control && _outputRegister is null;
        int word = 0;
        if (Reading)
        {
            word = SelectedDrive?.Read(Sector, cell - 16) ?? 0;
            _code.Check(word);
            _laterBlock = true;
            LoadInput((ushort)word);
        }

        _shift = 0;
        if (_outputRegister is { Control: false } data)
        {
            _compareError |= Reading && data.Word != word;
            _shift = data.Word;
            _outputRegister = null;
        }
    }

    private void LoadInput(ushort word)
    {
        _readLate |= _inputPending is not null;
        _inputPending = word;
    }

    private void WriteWord(int cell)
    {
        ushort word = 0;
        if ((_counter & DataShift) != 0)
        {
            word = (ushort)_shift;
            _code.Write(word);
            _laterBlock |= word != 0;
        }
        else if ((_counter & CodeShift) != 0)
        {
            word = NextCodeWord();
        }

        if (!_compareError && !_sectorOverflow && !_writeLate)
        {
            SelectedDrive?.Write(Sector, cell, word);
        }
    }

    // The code's two words shift out, with zeros behind them.
    private ushort NextCodeWord()
    {
        ushort word = (ushort)(_codeWords >> 16);
        _codeWords <<= 16;
        return word;
    }

    // Holds the bit counter until a block's 1 bit, after which its words start (60A, sheet 8).
    private void Hunt(int cell)
    {
        int one = SelectedDrive?.FindOne(Sector, cell) ?? -1;
        _hunting = one < 0;
        _edge = _hunting ? -1 : one + 1 + 16;
        if (!_hunting)
        {
            _code.Check(1);
        }
    }

    private void TakeControlWord(int word)
    {
        _tag = ((word >> 12) & 7) switch
        {
            1 => TridentTag.Control,
            3 => TridentTag.Head,
            5 => TridentTag.Cylinder,
            7 => TridentTag.Drive,
            _ => TridentTag.None
        };

        _lines = word & 0x0FFF;
        _strobe = true;
        if (_tag == TridentTag.Control)
        {
            SelectedDrive?.Control(_lines);
        }

        if ((word & WaitForSectorBit) != 0)
        {
            _edge = -1;
        }
        else
        {
            Strobe();
        }
    }

    // The strobe that takes a drive, cylinder or head number comes half a word later (60B, sheet 8), so one with bit 0
    // waits for the sector too.
    private void Strobe()
    {
        if (!_strobe)
        {
            return;
        }

        _strobe = false;
        switch (_tag)
        {
            case TridentTag.Drive:
                int number = _lines & 0xF;
                SelectedDrive = number < Drives.Length ? Drives[number] : null;
                break;
            case TridentTag.Cylinder:
                SelectedDrive?.Seek(_lines & 0x3FF);
                break;
            case TridentTag.Head:
                SelectedDrive?.SelectHead(_lines);
                break;
        }
    }
}
