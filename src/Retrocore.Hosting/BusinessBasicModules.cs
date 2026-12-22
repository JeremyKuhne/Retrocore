// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Machines.Apple3;
using System.Text;

namespace Retrocore.Hosting;

/// <summary>
///  Maps Business BASIC's invokable modules to the SDK's sources as <c>INVOKE</c> loads them: each module's source
///  assembled for the address and bank it is in.
/// </summary>
/// <remarks>
///  <para>
///   BASIC keeps a record for each procedure of the modules it has loaded, with the procedure's name and address, in
///   the modules' segment. A module's code starts with its first procedure, so the name of that one says which source
///   it is, and its address where the code starts. <c>INVOKE</c> replaces all of the modules before it, so one that has
///   gone, or moved, leaves the session.
///  </para>
/// </remarks>
internal sealed class BusinessBasicModules
{
    // A record: the procedure's name, its type, and its address, a pointer in its bank.
    private const int RecordSize = 16;
    private const int NameSize = 8;
    private const int TypeField = 8;
    private const int AddressField = 10;
    private const byte ProcedureType = 0x0B;
    private const byte FunctionType = 0x0C;

    // Where the window shows a bank, and the bank's size.
    private const int WindowStart = 0x2000;
    private const int WindowEnd = 0xA000;
    private const int BankMask = 0x7FFF;

    // The first procedure of each source, its name as the records have it.
    private static readonly Dictionary<string, string> s_sources = new(StringComparer.Ordinal)
    {
        ["READC   "] = "ReadCrt",
        ["TIMSET  "] = "TimeSet",
        ["INITVOLU"] = "Volumes",
        ["GETFONT "] = "Download",
        ["CONTROL "] = "Request",
        ["GRAFIXMO"] = "Bgraf",
        ["APPEND  "] = "Renumber"
    };

    private readonly Apple3Bus _bus;
    private readonly string _directory;

    // Each source as assembled at each address it was looked for at, null where it can't be read or has errors.
    private readonly Dictionary<(string Source, int Origin), AssemblyResult?> _assembled = [];
    private Dictionary<(string Source, int Origin, byte Bank), SourceMapModule> _mapped = [];

    /// <summary>
    ///  Prepares to map modules.
    /// </summary>
    /// <param name="bus">The machine's memory.</param>
    /// <param name="directory">The folder of the modules' sources.</param>
    internal BusinessBasicModules(Apple3Bus bus, string directory)
    {
        _bus = bus;
        _directory = directory;
    }

    /// <summary>
    ///  Gets the sources by the name of their first procedure, 8 characters.
    /// </summary>
    internal static IReadOnlyDictionary<string, string> Sources => s_sources;

    /// <summary>
    ///  Adds a session's module for each invokable module loaded since the last call, and removes those that are gone.
    /// </summary>
    /// <param name="debug">The session's modules.</param>
    /// <param name="records">
    ///  Where BASIC's records start, a pointer in the modules' bank, or null when nothing is invoked or BASIC isn't in
    ///  memory.
    /// </param>
    /// <param name="bank">The modules' bank.</param>
    /// <returns>Whether it changed any.</returns>
    internal bool Scan(DebugInfo debug, ushort? records, byte bank)
    {
        Dictionary<(string Source, int Origin, byte Bank), SourceMapModule> found = [];
        bool added = false;
        foreach ((string source, int origin) in records is { } start ? Loaded(start, bank) : [])
        {
            (string Source, int Origin, byte Bank) key = (source, origin, bank);
            // INVOKE can leave a stale copy of the records before the ones it moved, so a record can come twice.
            if (found.ContainsKey(key)) { continue; }
            if (Assemble(source, origin) is not { } code || !Matches(code, bank)) { continue; }
            if (!_mapped.TryGetValue(key, out SourceMapModule? module))
            {
                module = new SourceMapModule(code, _bus.BankArea(bank));
                debug.Add(module);
                added = true;
            }

            found[key] = module;
        }

        bool removed = false;
        foreach ((var key, SourceMapModule module) in _mapped)
        {
            if (found.ContainsKey(key)) { continue; }
            debug.Remove(module);
            removed = true;
        }

        _mapped = found;
        return added || removed;
    }

    // The sources BASIC's records name, and where each one's code starts. While INVOKE loads a file, what is there
    // may not be records yet, or may still have a procedure's number for its address, so the list ends at anything
    // else, and Matches checks the code.
    private List<(string Source, int Origin)> Loaded(ushort records, byte bank)
    {
        List<(string Source, int Origin)> loaded = [];
        Span<byte> name = stackalloc byte[NameSize];
        for (int at = Address(records); at + RecordSize <= WindowEnd; at += RecordSize)
        {
            if (Peek(at + TypeField) is not (ProcedureType or FunctionType)) { break; }
            for (int index = 0; index < NameSize; index++) { name[index] = Peek(at + index); }
            if (s_sources.TryGetValue(Encoding.ASCII.GetString(name), out string? source))
            {
                loaded.Add((source, Address(Peek(at + AddressField) | (Peek(at + AddressField + 1) << 8))));
            }
        }

        return loaded;

        byte Peek(int address) => _bus.PeekBank(bank, (ushort)address);
    }

    // Where the window shows what a pointer in the modules' bank points at, as CallModule finds a procedure.
    private static int Address(int pointer) => (pointer & BankMask) + WindowStart;

    // A source that can't be read or has errors has no module, as in SosDriverModules.
    private AssemblyResult? Assemble(string source, int origin)
    {
        if (_assembled.TryGetValue((source, origin), out AssemblyResult? result)) { return result; }
        try
        {
            result = Apple3SdkModules.Assemble(Path.Join(_directory, source + ".asm"), origin, 0x10000 - origin);
        }
        catch (Exception exception) when (exception is InvalidDataException or IOException or UnauthorizedAccessException)
        {
            result = null;
        }

        _assembled[(source, origin)] = result;
        return result;
    }

    // Whether memory holds a source's code: another module can have a procedure of the same name. The data changes as
    // the module runs, and BASIC leaves its relocation tables in memory, so only the instructions tell, and nine in ten
    // are enough, as a program can have changed some.
    private bool Matches(AssemblyResult code, byte bank)
    {
        ReadOnlySpan<byte> bytes = code.Sections[0].Bytes.Span;
        int instructions = 0, same = 0;
        foreach (AssemblySourceMapEntry entry in code.SourceMap)
        {
            if (string.IsNullOrEmpty(entry.AddressMode)) { continue; }
            if (entry.Address + entry.Size > WindowEnd) { return false; }
            instructions++;
            bool held = true;
            for (int index = 0; held && index < entry.Size; index++)
            {
                held = _bus.PeekBank(bank, (ushort)(entry.Address + index)) == bytes[entry.Offset + index];
            }

            if (held) { same++; }
        }

        return same * 10 >= instructions * 9;
    }
}
