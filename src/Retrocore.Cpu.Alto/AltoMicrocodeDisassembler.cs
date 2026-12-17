// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.Alto;

/// <summary>
///  Writes Alto microinstructions in the notation of Xerox's microassembler, Mu: clauses separated by commas, each a
///  chain of destinations ending in a source (<c>L&lt;- T&lt;- MD+T</c>), a function's name (<c>TASK</c>,
///  <c>BUS=0</c>) or the successor's address (<c>:325</c>).
/// </summary>
/// <remarks>
///  <para>
///   The names are the <i>Alto Hardware Manual</i>'s (May 1979): section 2's for the processor, 3.4's for the
///   emulator, 4's for the display tasks, 6's for the disk tasks, 7's for the Ethernet task, 8's for the control RAM
///   and appendix A's summary. Numbers are octal, as the Alto's documents give them. Mu's own source also names the
///   registers and labels the addresses; with neither known here, an R register is <c>R</c> and its number, an S
///   register <c>S</c> and its number (<c>M</c> for S0, which reads as M), and the successor is NEXT's value, before
///   any branch condition ORs into it.
///  </para>
///  <para>
///   The ALU's functions take the bus for <c>BUS</c> (section 2.1's table): <c>MD+T</c>, <c>R5 AND NOT T</c>,
///   <c>CONST[44] XOR T</c> for a constant whose value isn't known. <c>&amp;</c> joins bus sources gated together.
///   Destinations that take the bus rather than the ALU's output (<c>MD&lt;-</c>, <c>IR&lt;-</c> and the devices'
///   registers, and <c>T&lt;-</c> after the functions that load it from the bus) join the ALU's chain when the ALU
///   passes the bus through and form a chain of their own otherwise. A bus that reaches no destination is written
///   <c>SINK&lt;- bus</c>, as Mu writes it, when a function reads it or it has a source other than an R register or
///   BS 1's zero (memory, a constant, a device), so that every source shows; <c>ACSOURCE</c>, which also
///   dispatches, counts as such a source. The devices' functions that drive the bus
///   (<c>RSNF</c>, <c>EILFCT</c>, <c>EPFCT</c>) are written as its sources.
///  </para>
///  <para>
///   Which functions an F1 or F2 of 10B-17B, or a BS of 3 or 4, names depends on the task, and for F1 and BS on
///   whether the task is RAM-related (section 8.1): the emulator, and the tasks wired RAM-related, have the control
///   RAM's functions and S registers.
///  </para>
/// </remarks>
public sealed class AltoMicrocodeDisassembler
{
    private readonly ushort[] _constants;
    private readonly AltoControlStoreConfiguration _configuration;

    /// <summary>
    ///  Initializes a disassembler.
    /// </summary>
    /// <param name="configuration">The control store, which decides whether F1 13B is <c>SRB&lt;-</c>.</param>
    /// <param name="constants">
    ///  The constant ROM's 256 words, to write constants by value; empty to write them by address,
    ///  <c>CONST[addr]</c>.
    /// </param>
    /// <exception cref="ArgumentOutOfRangeException">The configuration isn't defined.</exception>
    /// <exception cref="ArgumentException">The constants are neither 256 words nor empty.</exception>
    public AltoMicrocodeDisassembler(
        AltoControlStoreConfiguration configuration = AltoControlStoreConfiguration.TwoKRom,
        ReadOnlySpan<ushort> constants = default)
    {
        if (!Enum.IsDefined(configuration))
        {
            throw new ArgumentOutOfRangeException(nameof(configuration));
        }

        if (!constants.IsEmpty && constants.Length != AltoEngine<IAltoEngineHost>.ConstantRomSize)
        {
            throw new ArgumentException("The constant ROM is 256 words.", nameof(constants));
        }

        _configuration = configuration;
        _constants = constants.ToArray();
    }

    /// <summary>
    ///  Gets or sets the RAM-related tasks, bit N for task N; the standard Alto wires only the emulator (section 8.1).
    /// </summary>
    public ushort RamRelatedTasks { get; set; } = 1;

    /// <summary>
    ///  Writes a microinstruction.
    /// </summary>
    /// <param name="instruction">The microinstruction.</param>
    /// <param name="task">The task that runs it, 0-17B.</param>
    /// <returns>The microinstruction in Mu's notation.</returns>
    /// <exception cref="ArgumentOutOfRangeException"><paramref name="task"/> is out of range.</exception>
    public string Disassemble(AltoMicroinstruction instruction, int task)
    {
        ArgumentOutOfRangeException.ThrowIfGreaterThan((uint)task, (uint)(AltoTasks.Count - 1), nameof(task));

        bool emulator = task == AltoTasks.Emulator;
        bool controlRam = emulator || (RamRelatedTasks & (1 << task)) != 0;
        int rSelect = instruction.RSelect;
        int aluf = instruction.AluFunction;
        int bs = instruction.BusSource;
        int f1 = instruction.Function1;
        int f2 = instruction.Function2;
        bool constant = f1 == AltoFunction1.Constant || f2 == AltoFunction2.Constant;
        bool loadsMar = f1 == AltoFunction1.LoadMar;
        int emulatorF2 = emulator && f2 >= 8 ? f2 : 0;

        List<string> clauses = [];
        List<string> functions = [];

        // The R register that RSELECT, ACSOURCE, ACDEST or DNS selects (section 3.4).
        string rName = emulatorF2 switch
        {
            AltoFunction2.AcSource => AcName("ACSOURCE", rSelect),
            AltoFunction2.AcDestination or AltoFunction2.DoNovaShift => AcName("ACDEST", rSelect),
            _ => $"R{Octal(rSelect)}",
        };

        // The bus: every source gated onto it, ANDed (sections 2.1, 2.2).
        List<string> busParts = [];
        if (constant || bs >= AltoBusSource.TaskSpecific4)
        {
            int address = (rSelect << 3) | bs;
            if (_constants.Length == 0)
            {
                // BS 4-7 select the constant ROM too; with no ROM given, their words are taken as all ones.
                if (constant)
                {
                    busParts.Add($"CONST[{Octal(address)}]");
                }
            }
            else if (constant || _constants[address] != 0xFFFF)
            {
                busParts.Add(Octal(_constants[address]));
            }
        }

        if (!constant)
        {
            switch (bs)
            {
                case AltoBusSource.ReadR:
                    busParts.Add(rName);
                    break;
                case AltoBusSource.LoadR:
                    busParts.Add("0");
                    break;
                case AltoBusSource.TaskSpecific3:
                    busParts.Add(controlRam ? rSelect == 0 ? "M" : $"S{Octal(rSelect)}" : TaskBusName(task, bs));
                    break;
                case AltoBusSource.TaskSpecific4:
                    if (!controlRam)
                    {
                        busParts.Add(TaskBusName(task, bs));
                    }

                    break;
                case AltoBusSource.ReadMemoryData:
                    busParts.Add("MD");
                    break;
                case AltoBusSource.ReadMouse:
                    busParts.Add("MOUSE");
                    break;
                case AltoBusSource.ReadDisplacement:
                    busParts.Add("DISP");
                    break;
            }
        }

        // Destinations: those that take the ALU's output, and those that take the bus.
        List<string> aluDestinations = [];
        List<string> busDestinations = [];
        bool readsBus = false;

        if (loadsMar)
        {
            aluDestinations.Add(f2 == AltoFunction2.StoreMemoryData ? "XMAR" : "MAR");
        }
        else if (f2 == AltoFunction2.StoreMemoryData)
        {
            busDestinations.Add("MD");
        }

        if (instruction.LoadL)
        {
            aluDestinations.Add("L");
        }

        if (instruction.LoadT)
        {
            (AltoAlu.LoadsTFromAlu(aluf) ? aluDestinations : busDestinations).Add("T");
        }

        // F1, 0-7 the same for every task; MAR<- and the constant are above, the shifts with the R load below.
        switch (f1)
        {
            case AltoFunction1.Task:
                functions.Add("TASK");
                break;
            case AltoFunction1.Block:
                functions.Add("BLOCK");
                break;
        }

        if (f1 >= 8)
        {
            Function1Name(task, controlRam, f1, busParts, busDestinations, functions, ref readsBus);
        }

        // F2.
        bool magicShown = false;
        bool novaShiftShown = false;
        switch (f2)
        {
            case AltoFunction2.BusIsZero:
                functions.Add("BUS=0");
                readsBus = true;
                break;
            case AltoFunction2.ShifterIsNegative:
                functions.Add("SH<0");
                break;
            case AltoFunction2.ShifterIsZero:
                functions.Add("SH=0");
                break;
            case AltoFunction2.Bus:
                functions.Add("BUS");
                readsBus = true;
                break;
            case AltoFunction2.AluCarry:
                functions.Add("ALUCY");
                break;
        }

        if (f2 >= 8)
        {
            if (emulator)
            {
                switch (f2)
                {
                    case AltoFunction2.BusOdd:
                        functions.Add("BUSODD");
                        readsBus = true;
                        break;
                    case AltoFunction2.Magic:
                        magicShown = f1 is AltoFunction1.LeftShift1 or AltoFunction1.RightShift1;
                        if (!magicShown)
                        {
                            functions.Add("MAGIC");
                        }

                        break;
                    case AltoFunction2.DoNovaShift:
                        // DNS stores R itself, whatever BS is (3.4).
                        novaShiftShown = true;
                        break;
                    case AltoFunction2.AcDestination:
                        if (constant || bs is not (AltoBusSource.ReadR or AltoBusSource.LoadR))
                        {
                            functions.Add("ACDEST");
                        }

                        break;
                    case AltoFunction2.LoadIr:
                        busDestinations.Add("IR");
                        break;
                    case AltoFunction2.IrDispatch:
                        functions.Add("IDISP");
                        break;
                    case AltoFunction2.AcSource:
                        if (constant || bs is not (AltoBusSource.ReadR or AltoBusSource.LoadR))
                        {
                            functions.Add("ACSOURCE");
                        }

                        break;
                    default:
                        functions.Add($"F2={Octal(f2)}");
                        break;
                }
            }
            else
            {
                Function2Name(task, f2, busDestinations, functions, ref readsBus);
            }
        }

        string bus = busParts.Count == 0 ? "177777" : string.Join(" & ", busParts);
        string busOperand = busParts.Count > 1 ? $"({bus})" : bus;

        // The ALU, its BUS input the bus above (2.1).
        string alu = aluf switch
        {
            1 => "T",
            2 => $"{busOperand} OR T",
            3 => $"{busOperand} AND T",
            4 => $"{busOperand} XOR T",
            5 => $"{busOperand}+1",
            6 => $"{busOperand}-1",
            7 => $"{busOperand}+T",
            8 => $"{busOperand}-T",
            9 => $"{busOperand}-T-1",
            10 => $"{busOperand}+T+1",
            11 => $"{busOperand}+SKIP",
            12 => $"{busOperand}.T",
            13 => $"{busOperand} AND NOT T",
            _ => bus,
        };

        bool aluPassesBus = aluf is 0 or 14 or 15;
        if (aluPassesBus)
        {
            aluDestinations.AddRange(busDestinations);
            busDestinations.Clear();
        }

        bool busShown = false;
        if (aluDestinations.Count > 0)
        {
            clauses.Add(Chain(aluDestinations, alu));
            busShown = aluf != 1;
        }

        if (busDestinations.Count > 0)
        {
            clauses.Add(Chain(busDestinations, bus));
            busShown = true;
        }

        // The R register loads from the shifter, on L, unless the bus is a constant; DNS stores it unless IR[12] is
        // set, which is run-time state, so DNS<- is always shown (2.1, 3.4).
        string shifter = f1 switch
        {
            AltoFunction1.LeftShift1 => magicShown ? "L MLSH 1" : "L LSH 1",
            AltoFunction1.RightShift1 => magicShown ? "L MRSH 1" : "L RSH 1",
            AltoFunction1.LeftCycle8 => "L LCY 8",
            _ => "L",
        };

        if (novaShiftShown || (!constant && bs == AltoBusSource.LoadR))
        {
            clauses.Add($"{(novaShiftShown ? AcName("DNS", rSelect) : rName)}<- {shifter}");
        }
        else if (f1 is AltoFunction1.LeftShift1 or AltoFunction1.RightShift1 or AltoFunction1.LeftCycle8)
        {
            // The shifter feeds only the SH tests here.
            clauses.Add(shifter);
        }

        if (!constant && controlRam && bs == AltoBusSource.TaskSpecific4 && rSelect != 0)
        {
            clauses.Add($"S{Octal(rSelect)}<- M");
        }

        // A bus no destination takes is written when something reads it or it has a source other than an R
        // register or BS 1's zero, so that no source is lost; ACSOURCE counts, as it also dispatches (3.4).
        bool acSource = emulatorF2 == AltoFunction2.AcSource;
        bool loadsR = !constant && bs == AltoBusSource.LoadR;
        bool busNamed = busParts.Exists(part => (part != rName || acSource) && !(loadsR && part == "0"));
        if (!busShown && busParts.Count > 0 && (readsBus || busNamed))
        {
            clauses.Add($"SINK<- {bus}");
        }

        clauses.AddRange(functions);
        clauses.Add($":{Octal(instruction.Next)}");
        return string.Join(", ", clauses);
    }

    private void Function1Name(
        int task,
        bool controlRam,
        int f1,
        List<string> busParts,
        List<string> busDestinations,
        List<string> functions,
        ref bool readsBus)
    {
        bool emulator = task == AltoTasks.Emulator;

        // The control RAM's functions, and the emulator's own (sections 3.4, 8, appendix A).
        if (controlRam && f1 <= AltoFunction1.LoadResetMode)
        {
            switch (f1)
            {
                case AltoFunction1.SwitchMode:
                    functions.Add("SWMODE");
                    break;
                case AltoFunction1.WriteRam:
                    functions.Add("WRTRAM");
                    break;
                case AltoFunction1.ReadRam:
                    functions.Add("RDRAM");
                    break;
                default:
                    busDestinations.Add(
                        !emulator && _configuration == AltoControlStoreConfiguration.ThreeKRam ? "SRB" : "RMR");

                    break;
            }

            return;
        }

        if (emulator)
        {
            switch (f1)
            {
                case AltoFunction1.LoadEmulatorSBank:
                    busDestinations.Add("ESRB");
                    return;
                case AltoFunction1.ReadHostNumber:
                    // The Ethernet interface gates the host address onto the bus (3.4).
                    busParts.Add("RSNF");
                    return;
                case AltoFunction1.StartFunction:
                    functions.Add("STARTF");
                    readsBus = true;
                    return;
            }
        }
        else if (task is AltoTasks.DiskSector or AltoTasks.DiskWord)
        {
            // Section 6.
            switch (f1)
            {
                case 9:
                    functions.Add("STROBE");
                    return;
                case 10:
                    busDestinations.Add("KSTAT");
                    return;
                case 11:
                    functions.Add("INCRECNO");
                    return;
                case 12:
                    functions.Add("CLRSTAT");
                    return;
                case 13:
                    busDestinations.Add("KCOMM");
                    return;
                case 14:
                    busDestinations.Add("KADR");
                    return;
                case 15:
                    busDestinations.Add("KDATA");
                    return;
            }
        }
        else if (task == AltoTasks.Ethernet)
        {
            // Section 7.
            switch (f1)
            {
                case 11:
                    // The FIFO's next word onto the bus.
                    busParts.Add("EILFCT");
                    return;
                case 12:
                    // The interface's status onto the bus, and a reset.
                    busParts.Add("EPFCT");
                    return;
                case 13:
                    functions.Add("EWFCT");
                    return;
            }
        }

        functions.Add($"F1={Octal(f1)}");
    }

    private static void Function2Name(
        int task,
        int f2,
        List<string> busDestinations,
        List<string> functions,
        ref bool readsBus)
    {
        string? name = task switch
        {
            // Section 6.
            AltoTasks.DiskSector or AltoTasks.DiskWord => f2 switch
            {
                8 => "INIT",
                9 => "RWC",
                10 => "RECNO",
                11 => "XFRDAT",
                12 => "SWRNRDY",
                13 => "NFER",
                14 => "STROBON",
                _ => null,
            },

            // Section 7.
            AltoTasks.Ethernet => f2 switch
            {
                8 => "EODFCT<-",
                9 => "EOSFCT",
                10 => "ERBFCT",
                11 => "EEFCT",
                12 => "EBFCT",
                13 => "ECBFCT",
                14 => "EISFCT",
                _ => null,
            },

            // Section 4.
            AltoTasks.DisplayWord when f2 == 8 => "DDR<-",
            AltoTasks.Cursor when f2 == 8 => "XPREG<-",
            AltoTasks.Cursor when f2 == 9 => "CSR<-",
            AltoTasks.DisplayHorizontal when f2 == 8 => "EVENFIELD",
            AltoTasks.DisplayHorizontal when f2 == 9 => "SETMODE",
            AltoTasks.DisplayVertical when f2 == 8 => "EVENFIELD",
            _ => null,
        };

        if (name is null)
        {
            functions.Add($"F2={Octal(f2)}");
        }
        else if (name.EndsWith("<-", StringComparison.Ordinal))
        {
            busDestinations.Add(name[..^2]);
        }
        else
        {
            functions.Add(name);
            readsBus |= name == "SETMODE";
        }
    }

    private static string TaskBusName(int task, int bs) => (task, bs) switch
    {
        (AltoTasks.DiskSector or AltoTasks.DiskWord, AltoBusSource.TaskSpecific3) => "KSTAT",
        (AltoTasks.DiskSector or AltoTasks.DiskWord, AltoBusSource.TaskSpecific4) => "KDATA",
        (AltoTasks.Ethernet, AltoBusSource.TaskSpecific4) => "EIDFCT",
        _ => $"BS{bs}",
    };

    /// <summary>
    ///  Names the R register that ACSOURCE, ACDEST or DNS select: the Nova accumulator in R0-R3 when RSELECT's high
    ///  bits are 0, as the emulator uses them, and otherwise with the four registers whose low bits they replace:
    ///  <c>ACDEST(R4-R7)</c>.
    /// </summary>
    private static string AcName(string name, int rSelect) =>
        (rSelect & ~3) == 0 ? name : $"{name}(R{Octal(rSelect & ~3)}-R{Octal(rSelect | 3)})";

    private static string Chain(List<string> destinations, string source) =>
        $"{string.Join("<- ", destinations)}<- {source}";

    private static string Octal(int value) => Convert.ToString(value, 8);
}
