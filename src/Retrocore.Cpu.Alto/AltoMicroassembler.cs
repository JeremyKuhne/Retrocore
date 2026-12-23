// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;

namespace Retrocore.Cpu.Alto;

/// <summary>
///  An assembler for Alto microcode in the language of Mu, Xerox's Alto microassembler.
/// </summary>
/// <remarks>
///  <para>
///   The language is the one <i>Mu: Alto Microassembler</i> (March 25, 1978, in <i>Alto Subsystems</i>, October 1979)
///   describes. A statement ends at a semicolon, and the rest of that line is a comment; blanks and control
///   characters are ignored, and so is a line's Bravo formatting (from Control-Z to the line's end). A statement is
///   one of these:
///  </para>
///  <list type="bullet">
///   <item>
///    <description>
///     <c>#file;</c> includes another source.
///    </description>
///   </item>
///   <item>
///    <description>
///     <c>$name$Lw1,w2,w3;</c> defines a literal symbol by the three words of the document's appendix I;
///     <c>$name$Rn;</c> names an R register; <c>$name$n;</c> declares a constant, at the first location of the
///     constant memory, searching up from 0, that is free or already holds its value; and <c>$name$Mb:v;</c>
///     declares a mask constant, whose bus source is <c>b</c>.
///    </description>
///   </item>
///   <item>
///    <description>
///     <c>!n,k,names;</c> reserves the lowest block of <c>k</c> consecutive microaddresses whose last address ANDed
///     with <c>n</c> is <c>n</c>, for the named labels in order; <c>%mask2,mask1,init,names;</c> reserves the lowest
///     locations from the lowest <c>P</c> with <c>P AND mask1 = init</c>, the names in order at <c>P</c> ORed with the
///     successive values of <c>mask2</c>'s bits (<c>%360,377,17,L0,L1</c> puts L0 at 17B and L1 at 37B). A name left
///     empty in either form leaves its address free for other statements.
///    </description>
///   </item>
///   <item>
///    <description>
///     An executable statement, <c>label: clause, clause, ...;</c>, placed at its label's reserved address or else at
///     the lowest free one. A clause is a goto (<c>:label</c>, into NEXT), a function (<c>TASK</c>, <c>BUS=0</c>) or an
///     assignment (<c>dest_dest_source</c>, where <c>_</c> is Mu's left arrow, also written <c>&lt;-</c> or
///     <c>←</c>).
///     Without a goto, NEXT is the next statement's address.
///    </description>
///   </item>
///  </list>
///  <para>
///   An assignment's destinations each require the source to define L, the bus or the ALU output; a source that
///   defines the bus where only the ALU output is missing gates the bus through the ALU (ALUF 0); otherwise the
///   source is split into a bus source and an ALU function (<c>MD+T+1</c>). A constant is gated with F1 = 7, or with
///   F2 = 7 when F1 is taken; constant 0 is left out when the statement loads R, which puts 0 on the bus.
///  </para>
///  <para>
///   A goto may also name a literal symbol of type 2, a defined address: <c>$name$L004120,0,0;</c> makes
///   <c>:name</c> put 120B into NEXT, for code in another bank.
///  </para>
///  <para>
///   Numbers are octal. R registers from 40B are the S registers and M of the RAM-related tasks (section 8.7 of the
///   hardware manual): as destinations they are BS 4 with RSELECT less 40B, as sources BS 3. Symbols are matched
///   with letter case ignored, as Mu's are.
///  </para>
/// </remarks>
public sealed partial class AltoMicroassembler
{
    private const int Words = 1024;

    // The document allows nesting to three levels: the first file and three more.
    private const int MaxIncludeDepth = 4;

    // Appendix I's types, octal there. For the data F2 types the scan's "legal as" column reads 14B as the source and
    // 15B as the destination, against its side-effect column (14B sets BS 1, loading R; 15B BS 0, reading it); the
    // side effects are what the hardware needs, and AltoMicroassemblerXeroxTests assembles Xerox's ROM0 source to
    // the dump with them.
    private const int TypeAddress = 2;
    private const int TypeRDestination = 3;
    private const int TypeRSource = 4;
    private const int TypeConstant = 5;
    private const int TypeBusSource = 6;
    private const int TypeFunction1 = 7;
    private const int TypeFunction1Destination = 8;
    private const int TypeShifter = 9;
    private const int TypeFunction2 = 10;
    private const int TypeFunction2Destination = 11;
    private const int TypeDataFunction2Destination = 12;
    private const int TypeDataFunction2Source = 13;
    private const int TypeEnd = 14;
    private const int TypeLSource = 15;
    private const int TypeLDestination = 16;
    private const int TypeFunction3 = 17;
    private const int TypeFunction3Destination = 18;
    private const int TypeFunction3Source = 19;
    private const int TypeAluFunction = 20;
    private const int TypeTDestination = 21;
    private const int TypeTSource = 22;
    private const int TypeMagicShifter = 25;
    private const int TypeMaskConstant = 26;
    private const int TypeFunction2Source = 27;
    private const int TypeFunction1Source = 28;
    private const int TypeExtendedMar = 29;

    // Appendix I's attribute word, its bits numbered from the most significant: bits 0-2 are 0 where a destination
    // requires L, the bus or the ALU output to be defined; bits 8-10 say the source defines them; bit 14 that it
    // defines the ALU output once something defines the bus.
    private const int RequiresL = 0x8000;
    private const int RequiresBus = 0x4000;
    private const int RequiresAlu = 0x2000;
    private const int DefinesL = 0x0080;
    private const int DefinesBus = 0x0040;
    private const int DefinesAlu = 0x0020;
    private const int DefinesAluWithBus = 0x0002;

    private readonly Func<string, string?> _readFile;
    private readonly Dictionary<string, Symbol> _symbols = [with(StringComparer.OrdinalIgnoreCase)];
    private readonly Dictionary<string, int> _labels = [with(StringComparer.OrdinalIgnoreCase)];
    private readonly Dictionary<string, int> _reserved = [with(StringComparer.OrdinalIgnoreCase)];
    private readonly HashSet<string> _mentioned = [with(StringComparer.OrdinalIgnoreCase)];
    private readonly List<AltoMicroassemblyDiagnostic> _diagnostics = [];
    private readonly List<Pending> _pending = [];
    private readonly uint[] _microcode = new uint[Words];
    private readonly AltoMicroassemblySource?[] _sources = new AltoMicroassemblySource?[Words];
    private readonly Slot[] _slots = new Slot[Words];
    private readonly ushort[] _constants = new ushort[AltoProms.ConstantWords];
    private readonly bool[] _constantsUsed = new bool[AltoProms.ConstantWords];
    private int _includeDepth;
    private int _previous = -1;

    private AltoMicroassembler(Func<string, string?> readFile)
    {
        _readFile = readFile;

        // Constant 0 is at location 0, where RSELECT and BS are both 0.
        _constantsUsed[0] = true;
    }

    /// <summary>
    ///  Assembles a source.
    /// </summary>
    /// <param name="file">The name of the source to start with.</param>
    /// <param name="readFile">
    ///  Reads a source by name, for <paramref name="file"/> and each <c>#</c> include; <see langword="null"/> if there
    ///  is no such file.
    /// </param>
    /// <returns>The microcode, the constants and any errors.</returns>
    public static AltoMicroassembly Assemble(string file, Func<string, string?> readFile)
    {
        ArgumentNullException.ThrowIfNull(file);
        ArgumentNullException.ThrowIfNull(readFile);

        AltoMicroassembler assembler = new(readFile);
        assembler.Include(file, file, line: 0);
        assembler.Finish();
        return new AltoMicroassembly(
            assembler._microcode,
            assembler._sources,
            assembler._constants,
            assembler._constantsUsed,
            assembler._labels,
            assembler._diagnostics);
    }

    private void Include(string file, string fromFile, int line)
    {
        string? text = _readFile(file);
        if (text is null)
        {
            Error(fromFile, line, $"There is no file '{file}'.");
            return;
        }

        if (_includeDepth >= MaxIncludeDepth)
        {
            Error(fromFile, line, $"Includes nest more than {MaxIncludeDepth - 1} deep.");
            return;
        }

        _includeDepth++;
        foreach ((string statement, string written, int start) in Statements(text))
        {
            Statement(file, start, statement, written);
        }

        _includeDepth--;
    }

    // Splits a source into statements: each ends at a semicolon, the rest of its line is a comment, and blanks and
    // control characters are left out (the written form keeps blanks, tabs and line ends as single spaces, trimmed).
    private static IEnumerable<(string Statement, string Written, int Line)> Statements(string text)
    {
        StringBuilder statement = new();
        StringBuilder written = new();
        int line = 1;
        int start = 0;
        bool comment = false;
        bool carriageReturn = false;
        foreach (char c in text)
        {
            // A line ends at a carriage return (the Alto's), a line feed, or both.
            if (c is '\n' && carriageReturn)
            {
                carriageReturn = false;
                continue;
            }

            carriageReturn = c is '\r';
            if (c is '\n' or '\r')
            {
                line++;
                comment = false;
                if (written.Length > 0)
                {
                    written.Append(' ');
                }

                continue;
            }

            if (comment)
            {
                continue;
            }

            if (c is '\u001A')
            {
                // Bravo formatting runs from Control-Z to the end of the line.
                comment = true;
                continue;
            }

            if (c is ';')
            {
                if (statement.Length > 0)
                {
                    yield return (statement.ToString(), written.ToString().Trim(), start);
                }

                statement.Clear();
                written.Clear();
                comment = true;
                continue;
            }

            if (char.IsWhiteSpace(c) || char.IsControl(c))
            {
                if (written.Length > 0 && c is ' ' or '\t')
                {
                    written.Append(' ');
                }

                continue;
            }

            if (statement.Length == 0)
            {
                start = line;
            }

            statement.Append(c);
            written.Append(c);
        }

        if (statement.Length > 0)
        {
            yield return (statement.ToString(), written.ToString().Trim(), start);
        }
    }

    private void Statement(string file, int line, string statement, string written)
    {
        switch (statement[0])
        {
            case '#':
                Include(statement[1..], file, line);
                break;
            case '$':
                Declaration(file, line, statement);
                break;
            case '!':
                Predefinition(file, line, statement[1..]);
                break;
            case '%':
                MaskedPredefinition(file, line, statement[1..]);
                break;
            default:
                Executable(file, line, statement, written);
                break;
        }
    }

    private void Error(string file, int line, string message) =>
        _diagnostics.Add(new AltoMicroassemblyDiagnostic(file, line, message));

    private static bool TryOctal(string text, out int value)
    {
        value = 0;
        if (text.Length == 0)
        {
            return false;
        }

        foreach (char c in text)
        {
            if (c is < '0' or > '7' || value > 0x1FFFFFF)
            {
                return false;
            }

            value = (value << 3) | (c - '0');
        }

        return true;
    }
}
