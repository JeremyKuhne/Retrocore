// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Basic;
using Retrocore.Hosting;
using System.Globalization;
using System.Text;
using System.Text.Json.Nodes;
using System.Text.RegularExpressions;
using Touki.Text;

namespace Retrocore.Debug;

// The BASIC thread's variables: its scopes, BASIC expressions for watches, hovers, the console, breakpoint conditions
// and logpoints, setting values, and breaking when a variable changes.
internal sealed partial class DebugSession
{
    private const int BasicReferences = 1_000_000;
    private const int BasicVariablesScope = BasicReferences + 1;
    private const int BasicArraysScope = BasicReferences + 2;
    private const int BasicFunctionsScope = BasicReferences + 3;
    private const int BasicLoopsScope = BasicReferences + 4;
    private const int BasicProgramScope = BasicReferences + 5;
    private const int BasicChildren = BasicReferences + 100;
    private const int ChunkSize = 100;
    private const string BasicDataPrefix = "basic:";

    // In a data breakpoint's id before the variable, whose it is, where subprograms have their own: the main program's,
    // or the subprogram's with the symbol table at an address.
    private const string MainScope = "MAIN";
    private const char ScopeEnd = '|';
    private const string NewVariableBetween =
        "BASIC can make a new variable only between statements: step on the BASIC thread first.";

    private const string NewLengthBetween =
        "BASIC can change a string's length only between statements: step on the BASIC thread first.";

    // Array and chunk references handed out since the last stop, and each listed variable's BASIC name.
    private readonly Dictionary<int, Func<List<JsonNode?>>> _basicChildren = [];
    private readonly Dictionary<(int Reference, string Name), string> _basicNames = [];
    private readonly List<(BreakpointState State, string Expression, string? Scope)> _basicWatches = [];
    private readonly Dictionary<BreakpointState, string> _basicWatchValues = [];

    // The caller each reference is of, where a BASIC's subprograms have variables of their own.
    private readonly Dictionary<int, BasicScope> _basicScopes = [];

    // The caller whose variables a request is about; null for the running statement's.
    private BasicScope? _basicScope;

    private IBasicMemory ScopeMemory => _basicScope?.Memory ?? Interpreter.Memory;

    private BasicVariables BasicVariablesNow => new(Basic, ScopeMemory);

    private BasicEvaluator Evaluator => new(Basic, ScopeMemory, DefinedFunction);

    // Answers a request with the variables of a caller, or with null the running statement's.
    private T InScope<T>(BasicScope? scope, Func<T> answer)
    {
        BasicScope? before = _basicScope;
        _basicScope = scope;
        try
        {
            return answer();
        }
        finally
        {
            _basicScope = before;
        }
    }

    // The caller a BASIC frame's variables are of; null for the running statement's, and for no frame.
    private BasicScope? FrameScope(int? frameId)
    {
        if (frameId is not >= BasicFrameBase || BasicRuntime?.Scopes is not { } scopes) { return null; }
        return scopes.LastOrDefault(scope => scope.Frame > 0 && scope.Frame <= frameId - BasicFrameBase);
    }

    // A reference to what a caller's scope lists, or an array.
    private int BasicChild(Func<int, List<JsonNode?>> children)
    {
        int reference = BasicChildren + _basicChildren.Count;
        _basicChildren[reference] = () => children(reference);
        if (_basicScope is { } scope) { _basicScopes[reference] = scope; }
        return reference;
    }

    // A BASIC frame's scopes: the same for every frame, since BASIC's variables are global, but for a caller of a
    // subprogram that has its own.
    private JsonObject BasicScopes()
    {
        if (ActiveBasic is null) { return new JsonObject { ["scopes"] = new JsonArray() }; }
        List<JsonNode?> scopes = [Scope("Variables", BasicVariablesScope), Scope("Arrays", BasicArraysScope)];
        if (Basic.Name == BasicDialect.AppleSoft.Name
            || Basic == BasicDialect.BusinessBasic
            || Basic is TiBasicDialect)
        {
            scopes.Add(Scope("Functions", BasicFunctionsScope));
        }

        scopes.Add(Scope("Loops", BasicLoopsScope));
        scopes.Add(Scope("Program", BasicProgramScope));
        return new JsonObject { ["scopes"] = scopes.ToJsonArray() };

        JsonObject Scope(string name, int scope) => new()
        {
            ["name"] = name,
            ["variablesReference"] = _basicScope is null
                ? scope
                : BasicChild(reference => ScopeVariables(scope, reference)),
            ["expensive"] = false
        };
    }

    // Clears the references a stop's Variables view used.
    private void ForgetBasicReferences()
    {
        _basicChildren.Clear();
        _basicNames.Clear();
        _basicScopes.Clear();
    }

    private JsonObject BasicVariablesOf(int reference)
    {
        List<JsonNode?> variables = InScope(
            _basicScopes.GetValueOrDefault(reference),
            () => ScopeVariables(reference, reference));

        return new JsonObject { ["variables"] = variables.ToJsonArray() };
    }

    // What a scope, an array or a part of one lists, under the reference it was given.
    private List<JsonNode?> ScopeVariables(int scope, int reference) => scope switch
    {
        BasicVariablesScope => SimpleVariables(reference),
        BasicArraysScope => ArrayVariables(),
        BasicFunctionsScope => FunctionVariables(),
        BasicLoopsScope => LoopVariables(),
        BasicProgramScope => ProgramVariables(),
        _ => _basicChildren.TryGetValue(scope, out Func<List<JsonNode?>>? children) ? children() : []
    };

    private List<JsonNode?> SimpleVariables(int reference)
    {
        BasicVariables variables = BasicVariablesNow;
        List<JsonNode?> list = [];
        foreach (BasicVariable variable in variables.Simple().Where(variable => variable.Kind != BasicVariableKind.Function))
        {
            string value = Show(variables, variable.Kind, variable.ValueAddress);
            list.Add(Item(reference, variable.Name, variable.Name, value, Type(variable.Kind)));
        }

        return list;
    }

    private List<JsonNode?> ArrayVariables()
    {
        BasicVariables variables = BasicVariablesNow;
        List<JsonNode?> list = [];
        foreach (BasicArray array in variables.Arrays())
        {
            int reference = BasicChild(own => Elements(array, 0, array.Count, own));
            string bounds = string.Join(",", array.Dimensions.Select(size => size - 1 + array.LowerBound));
            list.Add(new JsonObject
            {
                ["name"] = array.Name,
                ["value"] = $"{array.Name}({bounds}): {array.Count} elements",
                ["type"] = $"{Type(array.Kind)} array",
                ["variablesReference"] = reference
            });
        }

        return list;
    }

    // An array's elements, or groups of a hundred for a larger one.
    private List<JsonNode?> Elements(BasicArray array, int first, int end, int reference)
    {
        List<JsonNode?> list = [];
        if (end - first > ChunkSize)
        {
            for (int start = first; start < end; start += ChunkSize)
            {
                int stop = Math.Min(start + ChunkSize, end);
                int from = start;
                int chunk = BasicChild(own => Elements(array, from, stop, own));
                list.Add(new JsonObject
                {
                    ["name"] = $"[{start + array.LowerBound}..{stop - 1 + array.LowerBound}]",
                    ["value"] = "",
                    ["variablesReference"] = chunk
                });
            }

            return list;
        }

        BasicVariables variables = BasicVariablesNow;
        for (int index = first; index < end; index++)
        {
            int[] subscripts = array.Subscripts(index);
            string name = $"{array.Name}({string.Join(",", subscripts)})";
            string value = Show(variables, array.Kind, array.ElementAddress(subscripts));
            list.Add(Item(reference, $"({string.Join(",", subscripts)})", name, value, Type(array.Kind)));
        }

        return list;
    }

    private List<JsonNode?> FunctionVariables()
    {
        List<JsonNode?> list = [];
        string undefined = Basic == BasicDialect.BusinessBasic ? "undefined" : "defined";
        foreach (BasicVariable function in BasicVariablesNow.Simple().Where(variable => variable.Kind == BasicVariableKind.Function))
        {
            // TI BASIC's functions have names as variables do, and may have no parameter.
            string name = Basic is TiBasicDialect ? function.Name : $"FN {function.Name}";
            string value = DefinedFunction(function.Name) is { } definition
                ? $"{name}{(definition.Parameter.Length == 0 ? "" : $"({definition.Parameter})")} = {definition.Body}"
                : undefined;

            list.Add(new JsonObject
            {
                ["name"] = name,
                ["value"] = value,
                ["variablesReference"] = 0
            });
        }

        return list;
    }

    private List<JsonNode?> LoopVariables()
    {
        BasicVariables variables = BasicVariablesNow;
        IReadOnlyList<BasicVariable> simple = variables.Simple();
        BasicEvaluator evaluator = Evaluator;
        List<JsonNode?> list = [];
        foreach (BasicLoop loop in variables.Loops(
            _basicScope?.Stack ?? BasicStackTop,
            Interpreter.ForSize,
            Interpreter.GosubSize))
        {
            BasicVariable? variable = simple.FirstOrDefault(found => found.ValueAddress == loop.VariableAddress);
            string name = variable?.Name ?? $"${loop.VariableAddress:X4}";
            string now = variable is null ? "?" : Show(variables, variable.Kind, variable.ValueAddress);
            // MSX BASIC's FOR has made the limit and step its variable's type already, so as doubles they show all they hold.
            bool isDouble = Basic is MsxBasicDialect;
            string limit = evaluator.Format(new(new(loop.Limit), isDouble));
            string step = evaluator.Format(new(new(loop.Step), isDouble));
            string value = $"{now} TO {limit} STEP {step} (FOR in line {loop.Line})";
            list.Add(new JsonObject { ["name"] = name, ["value"] = value, ["variablesReference"] = 0 });
        }

        return list;
    }

    private List<JsonNode?> ProgramVariables()
    {
        string line = BasicDirect ? "direct mode" : CurrentLine.ToString(CultureInfo.InvariantCulture);
        string Span(int from, int to) => $"${from:X4}-${Math.Max(from, to - 1):X4} ({Math.Max(0, to - from)} bytes)";
        if (Basic is IntegerBasicDialect)
        {
            // Integer BASIC's variables grow up from LOMEM to PV, and its program down from HIMEM to PP.
            int lomem = Word(IntegerBasicDialect.LoMem);
            int pv = Word(IntegerBasicDialect.Pv);
            int pp = Word(IntegerBasicDialect.Pp);
            int himem = Word(IntegerBasicDialect.HiMem);
            return
            [
                new JsonObject { ["name"] = "Variables", ["value"] = Span(lomem, pv), ["variablesReference"] = 0 },
                new JsonObject { ["name"] = "Free", ["value"] = Span(pv, pp), ["variablesReference"] = 0 },
                new JsonObject { ["name"] = "Program", ["value"] = Span(pp, himem), ["variablesReference"] = 0 },
                new JsonObject { ["name"] = "Current line", ["value"] = line, ["variablesReference"] = 0 }
            ];
        }

        if (Basic == BasicDialect.BusinessBasic) { return BusinessProgramVariables(line); }
        if (Basic == BasicDialect.BbcBasic) { return BbcProgramVariables(line, Span); }
        if (Basic is AtariBasicDialect) { return AtariProgramVariables(line, Span); }
        if (Basic is SmartBasicDialect) { return SmartBasicProgramVariables(line, Span); }
        if (Basic is Level1Dialect) { return Level1ProgramVariables(line, Span); }
        if (Basic is TiBasicDialect) { return TiProgramVariables(line, Span); }
        if (Basic is SpectrumBasicDialect) { return SpectrumProgramVariables(line, Span); }
        if (Basic is Zx81BasicDialect) { return Zx81ProgramVariables(line, Span); }
        if (Basic is LocomotiveBasicDialect locomotive)
        {
            return LocomotiveProgramVariables(locomotive.Layout, line, Span);
        }

        BasicPointers pointers = Basic.Pointers;
        int start = Word(pointers.ProgramStart);
        int variables = Word(pointers.Variables);

        // BASIC 7.0's program ends at TEXT_TOP in bank 0; its variables, arrays and strings are in bank 1.
        int end = variables;
        if (!Basic.VariablesFollowProgram && pointers.ProgramEnd is int programEnd) { end = Word(programEnd); }
        int arrays = Word(pointers.Arrays);
        int free = Word(pointers.FreeStart);
        int strings = Word(pointers.StringBottom);
        int top = Word(pointers.MemoryTop);
        string data = $"${Word(pointers.DataPointer) + 1:X4}";
        return
        [
            new JsonObject { ["name"] = "Program", ["value"] = Span(start, end), ["variablesReference"] = 0 },
            new JsonObject { ["name"] = "Variables", ["value"] = Span(variables, arrays), ["variablesReference"] = 0 },
            new JsonObject { ["name"] = "Arrays", ["value"] = Span(arrays, free), ["variablesReference"] = 0 },
            new JsonObject { ["name"] = "Free", ["value"] = Span(free, strings), ["variablesReference"] = 0 },
            new JsonObject { ["name"] = "Strings", ["value"] = Span(strings, top), ["variablesReference"] = 0 },
            new JsonObject { ["name"] = "Current line", ["value"] = line, ["variablesReference"] = 0 },
            new JsonObject { ["name"] = "Next DATA", ["value"] = data, ["variablesReference"] = 0 }
        ];
    }

    // Atari BASIC's memory, in its order above LOMEM's token buffer: the variable name table from VNTP, the value
    // table, the program from STMTAB, the strings and arrays from STARP, the run-time stack from RUNSTK up to BASIC's
    // MEMTOP, and free space up to the OS's MEMTOP. DATA_LINE holds the number of the line READ reads.
    private List<JsonNode?> AtariProgramVariables(string line, Func<int, int, string> span)
    {
        int vntp = Word(AtariBasicDialect.Vntp);
        int vvtp = Word(AtariBasicDialect.Vvtp);
        int stmtab = Word(AtariBasicDialect.Stmtab);
        int starp = Word(AtariBasicDialect.Starp);
        int stack = Word(AtariBasicDialect.Runstk);
        int memtop = Word(AtariBasicDialect.BasicMemtop);
        int top = Word(AtariBasicDialect.OsMemtop);
        string data = Word(AtariBasicDialect.DataLine).ToString(CultureInfo.InvariantCulture);
        return
        [
            new JsonObject { ["name"] = "Variable names", ["value"] = span(vntp, vvtp), ["variablesReference"] = 0 },
            new JsonObject { ["name"] = "Variable values", ["value"] = span(vvtp, stmtab), ["variablesReference"] = 0 },
            new JsonObject { ["name"] = "Program", ["value"] = span(stmtab, starp), ["variablesReference"] = 0 },
            new JsonObject { ["name"] = "Strings, arrays", ["value"] = span(starp, stack), ["variablesReference"] = 0 },
            new JsonObject { ["name"] = "Run-time stack", ["value"] = span(stack, memtop), ["variablesReference"] = 0 },
            new JsonObject { ["name"] = "Free", ["value"] = span(memtop, top + 1), ["variablesReference"] = 0 },
            new JsonObject { ["name"] = "Current line", ["value"] = line, ["variablesReference"] = 0 },
            new JsonObject { ["name"] = "DATA line", ["value"] = data, ["variablesReference"] = 0 }
        ];
    }

    // SmartBASIC's memory, up from LOMEM: the symbol table, the names area after it (the built-in functions' names),
    // string space up to STRINGS_TOP, free space, then the values (reals' and arrays') growing down from the line
    // index to just above VARIABLES_BOTTOM (with any room a HIMEM: has set aside below the index), then the
    // program, its line index first, up to $D180.
    private List<JsonNode?> SmartBasicProgramVariables(string line, Func<int, int, string> span)
    {
        int table = Word(SmartBasicDialect.SymbolTable);
        int names = Word(SmartBasicDialect.ArraysStart);
        int namesEnd = Word(SmartBasicDialect.ArraysEnd);
        int strings = Word(SmartBasicDialect.StringsStart);
        int stringsTop = Word(SmartBasicDialect.StringsTop);
        int values = Word(SmartBasicDialect.VariablesBottom) + 1;
        int program = Word(SmartBasicDialect.LineIndex);
        return
        [
            new JsonObject { ["name"] = "Symbol table", ["value"] = span(table, names), ["variablesReference"] = 0 },
            new JsonObject { ["name"] = "Names", ["value"] = span(names, namesEnd), ["variablesReference"] = 0 },
            new JsonObject { ["name"] = "Strings", ["value"] = span(strings, stringsTop), ["variablesReference"] = 0 },
            new JsonObject { ["name"] = "Free", ["value"] = span(stringsTop, values), ["variablesReference"] = 0 },
            new JsonObject { ["name"] = "Values", ["value"] = span(values, program), ["variablesReference"] = 0 },
            new JsonObject
            {
                ["name"] = "Program",
                ["value"] = span(program, SmartBasicDialect.ProgramTop),
                ["variablesReference"] = 0
            },
            new JsonObject { ["name"] = "Current line", ["value"] = line, ["variablesReference"] = 0 }
        ];
    }

    // TI BASIC's VDP RAM, up from the value stack: free space, the strings, the symbols and files, then the program to
    // the memory's end, its line number table first. DataPointer has $FF in its first byte after the last DATA item.
    private List<JsonNode?> TiProgramVariables(string line, Func<int, int, string> span)
    {
        int stack = Word(TiBasicDialect.ValueStack) + 8;
        int limit = Word(TiBasicDialect.ValueStackLimit) + 1;
        int free = Word(TiBasicDialect.FreeEnd) + 1;
        int data = Word(TiBasicDialect.DataPointer);
        string next = data >> 8 == 0xFF ? "none" : $"${data:X4}";
        (int start, int end) = Basic.ProgramBounds(Interpreter.Memory);
        int symbols = start;
        List<JsonNode?> expansion = [];
        if (Basic is TiExtendedBasicDialect && Word(TiExtendedBasicDialect.ExpansionTop) != 0)
        {
            // With the 32K memory expansion the symbols are up to the VDP RAM's end, and the numbers below the program.
            symbols = Word(TiBasicDialect.MemoryTop) + 1;
            int numbers = Word(TiExtendedBasicDialect.ExpansionFreeEnd) + 1;
            expansion.Add(new JsonObject
            {
                ["name"] = "Numbers",
                ["value"] = span(numbers, start),
                ["variablesReference"] = 0
            });
        }

        return
        [
            new JsonObject { ["name"] = "Free", ["value"] = span(stack, limit), ["variablesReference"] = 0 },
            new JsonObject { ["name"] = "Strings", ["value"] = span(limit, free), ["variablesReference"] = 0 },
            new JsonObject { ["name"] = "Variables", ["value"] = span(free, symbols), ["variablesReference"] = 0 },
            .. expansion,
            new JsonObject { ["name"] = "Program", ["value"] = span(start, end), ["variablesReference"] = 0 },
            new JsonObject { ["name"] = "Current line", ["value"] = line, ["variablesReference"] = 0 },
            new JsonObject { ["name"] = "Next DATA", ["value"] = next, ["variablesReference"] = 0 }
        ];
    }

    // Spectrum BASIC's memory, in its order: the program, the variables, the line that is typed and the workspace up to
    // the calculator's stack, free space, then the machine's stack, with the GO SUBs above it, up to RAMTOP. DATADD is
    // before the program until a READ.
    private List<JsonNode?> SpectrumProgramVariables(string line, Func<int, int, string> span)
    {
        int start = Word(SpectrumBasicDialect.Prog);
        int variables = Word(SpectrumBasicDialect.Vars);
        int typed = Word(SpectrumBasicDialect.EditLine);
        int free = Word(SpectrumBasicDialect.CalculatorTop);
        int stack = Interpreter.LiveStack;
        int top = Word(SpectrumBasicDialect.LastRamByte) + 1;
        string data = $"${Word(SpectrumBasicDialect.DataAddress) + 1:X4}";
        return
        [
            new JsonObject { ["name"] = "Program", ["value"] = span(start, variables), ["variablesReference"] = 0 },
            new JsonObject { ["name"] = "Variables", ["value"] = span(variables, typed), ["variablesReference"] = 0 },
            new JsonObject { ["name"] = "Workspace", ["value"] = span(typed, free), ["variablesReference"] = 0 },
            new JsonObject { ["name"] = "Free", ["value"] = span(free, stack), ["variablesReference"] = 0 },
            new JsonObject { ["name"] = "Stack", ["value"] = span(stack, top), ["variablesReference"] = 0 },
            new JsonObject { ["name"] = "Current line", ["value"] = line, ["variablesReference"] = 0 },
            new JsonObject { ["name"] = "Next DATA", ["value"] = data, ["variablesReference"] = 0 }
        ];
    }

    // ZX81 BASIC's memory, in its order: the program, the screen, the variables, the line that is typed and the workspace
    // up to the calculator's stack's end, free space, then the machine's stack, with the GOSUBs above it, up to RAMTOP.
    private List<JsonNode?> Zx81ProgramVariables(string line, Func<int, int, string> span)
    {
        int screen = Word(Zx81BasicDialect.Screen);
        int variables = Word(Zx81BasicDialect.Vars);
        int typed = Word(Zx81BasicDialect.EditLine);
        int free = Word(Zx81BasicDialect.CalculatorTop);
        int stack = Interpreter.LiveStack;
        string program = span(Zx81BasicDialect.Program, screen);
        string top = span(stack, Word(Zx81BasicDialect.MemoryEnd));
        return
        [
            new JsonObject { ["name"] = "Program", ["value"] = program, ["variablesReference"] = 0 },
            new JsonObject { ["name"] = "Screen", ["value"] = span(screen, variables), ["variablesReference"] = 0 },
            new JsonObject { ["name"] = "Variables", ["value"] = span(variables, typed), ["variablesReference"] = 0 },
            new JsonObject { ["name"] = "Workspace", ["value"] = span(typed, free), ["variablesReference"] = 0 },
            new JsonObject { ["name"] = "Free", ["value"] = span(free, stack), ["variablesReference"] = 0 },
            new JsonObject { ["name"] = "Stack", ["value"] = top, ["variablesReference"] = 0 },
            new JsonObject { ["name"] = "Current line", ["value"] = line, ["variablesReference"] = 0 }
        ];
    }

    // Locomotive BASIC's memory, in its order: the program, the variables, the arrays, free space, then the strings up to
    // HIMEM or to what SYMBOL AFTER and the files' buffers have taken below it. Its stack has a place of its own.
    private List<JsonNode?> LocomotiveProgramVariables(LocomotiveLayout layout, string line, Func<int, int, string> span)
    {
        int start = Word(layout.ProgramBase) + 1;
        int variables = Word(layout.Variables);
        int arrays = Word(layout.Arrays);
        int free = Word(layout.FreeStart);
        int strings = Word(layout.StringBottom) + 1;
        int top = Word(layout.StringTop) + 1;
        string stack = span(layout.Stack, Interpreter.LiveStack);
        string data = $"&{Word(layout.DataText) + 1:X4}";
        return
        [
            new JsonObject { ["name"] = "Program", ["value"] = span(start, variables), ["variablesReference"] = 0 },
            new JsonObject { ["name"] = "Variables", ["value"] = span(variables, arrays), ["variablesReference"] = 0 },
            new JsonObject { ["name"] = "Arrays", ["value"] = span(arrays, free), ["variablesReference"] = 0 },
            new JsonObject { ["name"] = "Free", ["value"] = span(free, strings), ["variablesReference"] = 0 },
            new JsonObject { ["name"] = "Strings", ["value"] = span(strings, top), ["variablesReference"] = 0 },
            new JsonObject { ["name"] = "Stack", ["value"] = stack, ["variablesReference"] = 0 },
            new JsonObject { ["name"] = "Current line", ["value"] = line, ["variablesReference"] = 0 },
            new JsonObject { ["name"] = "Next DATA", ["value"] = data, ["variablesReference"] = 0 }
        ];
    }

    // Level I's memory: the program from $4200 to TXTUNF, then free space, into which A(n) grows down from MEMTOP.
    // DATAPTR is where READ takes its next item, or 0 before the first READ.
    private List<JsonNode?> Level1ProgramVariables(string line, Func<int, int, string> span)
    {
        int end = Word(Level1Dialect.TextEnd);
        int top = Word(Level1Dialect.MemoryTop);
        int data = Word(Basic.Pointers.DataPointer);
        string next = data == 0 ? "the first" : $"${data:X4}";
        string program = span(Level1Dialect.ProgramStart, end);
        string free = span(end, top);
        return
        [
            new JsonObject { ["name"] = "Program", ["value"] = program, ["variablesReference"] = 0 },
            new JsonObject { ["name"] = "Free, A(n) at its top", ["value"] = free, ["variablesReference"] = 0 },
            new JsonObject { ["name"] = "Current line", ["value"] = line, ["variablesReference"] = 0 },
            new JsonObject { ["name"] = "Next DATA", ["value"] = next, ["variablesReference"] = 0 }
        ];
    }

    // BBC BASIC's memory, in its order: the program from PAGE to TOP, the variables on the heap from LOMEM, free space
    // up to BASIC's stack, which runs down from HIMEM.
    private List<JsonNode?> BbcProgramVariables(string line, Func<int, int, string> span)
    {
        int page = Target.Processor.Peek(BbcBasicDialect.PageHigh) << 8;
        int top = Word(BbcBasicDialect.Top);
        int lomem = Word(BbcBasicDialect.Lomem);
        int heap = Word(BbcBasicDialect.Heap);
        int stack = Word(BbcBasicDialect.BasicStack);
        int himem = Word(BbcBasicDialect.Himem);
        string data = $"&{Word(BbcBasicDialect.DataPointerAddress):X4}";
        return
        [
            new JsonObject { ["name"] = "Program", ["value"] = span(page, top), ["variablesReference"] = 0 },
            new JsonObject { ["name"] = "Variables", ["value"] = span(lomem, heap), ["variablesReference"] = 0 },
            new JsonObject { ["name"] = "Free", ["value"] = span(heap, stack), ["variablesReference"] = 0 },
            new JsonObject { ["name"] = "BASIC's stack", ["value"] = span(stack, himem), ["variablesReference"] = 0 },
            new JsonObject { ["name"] = "Current line", ["value"] = line, ["variablesReference"] = 0 },
            new JsonObject { ["name"] = "Next DATA", ["value"] = data, ["variablesReference"] = 0 }
        ];
    }

    // Business BASIC's memory, in its order: the program, then the arrays and the simple variables, then free space
    // up to the strings; its pointers reach banked memory, so each span gives its X-byte.
    private List<JsonNode?> BusinessProgramVariables(string line)
    {
        IBasicMemory memory = Interpreter.Memory;
        BasicPointers pointers = Basic.Pointers;
        int Pointer(int address) => BusinessBasicDialect.Pointer(memory, address);
        string Span(int from, int to)
        {
            string first = BusinessBasicDialect.Describe(from);
            string last = BusinessBasicDialect.Describe(Math.Max(from, to - 1));
            return $"{first}-{last} ({Math.Max(0, to - from)} bytes)";
        }

        int start = Pointer(pointers.ProgramStart);
        int arrays = Pointer(pointers.Arrays);
        int variables = Pointer(pointers.Variables);
        int free = Pointer(pointers.FreeStart);
        int strings = Pointer(pointers.StringBottom);
        int top = Pointer(pointers.MemoryTop);
        return
        [
            new JsonObject { ["name"] = "Program", ["value"] = Span(start, arrays), ["variablesReference"] = 0 },
            new JsonObject { ["name"] = "Arrays", ["value"] = Span(arrays, variables), ["variablesReference"] = 0 },
            new JsonObject { ["name"] = "Variables", ["value"] = Span(variables, free), ["variablesReference"] = 0 },
            new JsonObject { ["name"] = "Free", ["value"] = Span(free, strings), ["variablesReference"] = 0 },
            new JsonObject { ["name"] = "Strings", ["value"] = Span(strings, top), ["variablesReference"] = 0 },
            new JsonObject { ["name"] = "Current line", ["value"] = line, ["variablesReference"] = 0 }
        ];
    }

    // A Variables view entry for a BASIC value, remembering the BASIC name that sets or watches it.
    private JsonObject Item(int reference, string name, string expression, string value, string type)
    {
        _basicNames[(reference, name)] = expression;
        return new JsonObject
        {
            ["name"] = name,
            ["value"] = value,
            ["type"] = type,
            ["evaluateName"] = expression,
            ["variablesReference"] = 0
        };
    }

    private string Show(BasicVariables variables, BasicVariableKind kind, int address) =>
        Evaluator.Format(new(variables.Read(kind, address), kind == BasicVariableKind.Double));

    private static string Type(BasicVariableKind kind) => kind switch
    {
        BasicVariableKind.Integer => "integer",
        BasicVariableKind.String => "string",
        BasicVariableKind.Single => "single",
        BasicVariableKind.Double => "double",
        BasicVariableKind.Long => "long integer",
        _ => "real"
    };

    // Evaluates a BASIC expression for a watch, a hover or the console.
    private JsonObject EvaluateBasic(string expression)
    {
        BasicEvaluator evaluator = Evaluator;
        BasicResult result = evaluator.Evaluate(expression);
        return new JsonObject
        {
            ["result"] = evaluator.Format(result),
            ["type"] = result.Value.IsString ? "string" : "number",
            ["variablesReference"] = 0
        };
    }

    // A DEF FN function's parameter and body, from its DEF in the program: for Business BASIC the last that ran.
    private (string Parameter, string Body)? DefinedFunction(string name)
    {
        if (Basic == BasicDialect.BusinessBasic) { return BasicVariablesNow.BusinessDefinition(name); }
        if (View() is not { } view) { return null; }

        // Extended BASIC's subprograms have functions of their own, whose symbols have their places.
        (BasicSourceLine Line, int Statement)? defined = Basic is TiExtendedBasicDialect
            ? DefinitionPlace(view, name)
            : null;

        foreach (BasicSourceLine line in view.Source.NumberedLines)
        {
            for (int statement = 0; statement < line.Statements.Count; statement++)
            {
                if (defined is { } only && (line.Number, statement) != (only.Line.Number, only.Statement)) { continue; }

                // BBC BASIC's names are case-sensitive, and its DEF FN may have no parameter: FNa is not FNA.
                bool bbc = Basic is BbcBasicDialect;
                Regex definition = bbc ? BbcDefinition() : Basic is TiBasicDialect ? TiDefinition() : Definition();
                Match match = definition.Match(view.Text(line, statement));
                StringComparison comparison = bbc ? StringComparison.Ordinal : StringComparison.OrdinalIgnoreCase;
                if (match.Success && string.Equals(match.Groups["name"].Value, name, comparison))
                {
                    return (match.Groups["parameter"].Value, match.Groups["body"].Value.Trim());
                }
            }
        }

        return null;
    }

    // Where the DEF of the function a name has now is: on the last line that starts before the place its symbol has.
    private (BasicSourceLine Line, int Statement)? DefinitionPlace(BasicView view, string name)
    {
        if (BasicVariablesNow.Find(name) is not { Kind: BasicVariableKind.Function } function) { return null; }
        int address = Word(function.ValueAddress);
        KeyValuePair<int, int> line = view.Addresses.Where(line => line.Value <= address).MaxBy(line => line.Value);
        return Locate(view, line.Key, address);
    }

    // A subscript as BASIC takes it: TI BASIC, Spectrum BASIC, ZX81 BASIC and Locomotive BASIC round it, a half up, and the
    // others drop its fraction.
    private int Subscript(BasicValue value)
    {
        if (value.IsString) { throw new ArgumentException("A subscript is a number."); }
        bool rounds = Basic is TiBasicDialect or SinclairBasicDialect or LocomotiveBasicDialect;
        return (int)(rounds ? Math.Floor(value.Number + 0.5) : Math.Truncate(value.Number));
    }

    // Whether BASIC is at its prompt or a statement's start, so that what its memory holds can move.
    private bool BetweenStatements => BasicDirect
        || (ActiveBasic is not null
            && Target.Processor.IsInstructionBoundary
            && Interpreter.StatementStart((ushort)Target.Processor.ProgramCounter) is not null);

    // Sets a BASIC variable or array element from a BASIC expression: setExpression, and setVariable by name.
    private JsonObject SetBasic(string target, string value)
    {
        Match match = Assignable.Match(target);
        if (!match.Success) { throw new ArgumentException($"'{target}' is not a BASIC variable or array element."); }
        BasicEvaluator evaluator = Evaluator;
        BasicResult result = evaluator.Evaluate(value);
        BasicVariables variables = BasicVariablesNow;
        string name = match.Groups["name"].Value;
        BasicVariableKind kind;
        int address;
        if (match.Groups["subscripts"].Success)
        {
            // A string with one dimension is a string of a fixed length, not an array.
            if (Basic is SinclairBasicDialect
                && variables.FindArray(name) is null
                && variables.Find(name) is { Kind: BasicVariableKind.String })
            {
                throw new InvalidOperationException($"Set all of {name}: a part of a string can't be set here.");
            }

            BasicArray array = variables.FindArray(name)
                ?? throw new InvalidOperationException($"BASIC has no array {name} yet; DIM it first.");

            string[] texts = match.Groups["subscripts"].Value.Split(',');
            int[] subscripts = [.. texts.Select(text => Subscript(evaluator.Evaluate(text).Value))];
            (kind, address) = (array.Kind, array.ElementAddress(subscripts));
        }
        else
        {
            BasicVariable? variable = variables.Find(name);
            if (variable is null)
            {
                // SmartBASIC and TI BASIC make no variable from here, between statements or not: Create says why.
                if (!BetweenStatements && Basic is not (SmartBasicDialect or TiBasicDialect))
                {
                    throw new InvalidOperationException(NewVariableBetween);
                }

                variable = variables.Create(name);
            }

            (kind, address) = (variable.Kind, variable.ValueAddress);

            // A Spectrum or ZX81 string of another length moves all that is after it.
            if (Basic is SinclairBasicDialect
                && kind == BasicVariableKind.String
                && !BetweenStatements
                && !variables.IsFixedSinclairString(address)
                && variables.Read(kind, address).Text?.Length != result.Value.Text?.Length)
            {
                throw new InvalidOperationException(NewLengthBetween);
            }
        }

        variables.Write(kind, address, result.Value);
        NotifyMemory();
        Notify("invalidated", new JsonObject { ["areas"] = new JsonArray("variables") });
        return new JsonObject
        {
            ["value"] = Show(variables, kind, address),
            ["type"] = Type(kind),
            ["variablesReference"] = 0
        };
    }

    // Sets a value in a BASIC scope.
    private JsonObject SetBasicVariable(int reference, string name, string value) =>
        _basicNames.TryGetValue((reference, name), out string? expression)
            ? InScope(_basicScopes.GetValueOrDefault(reference), () => SetBasic(expression, value))
            : throw new ArgumentException($"{name} cannot be set.");

    // The data breakpoint id for a BASIC variable or element, from the Variables view or a watch.
    private JsonObject? BasicDataBreakpointInfo(int reference, string name, int? frameId)
    {
        string? expression = reference != 0 ? _basicNames.GetValueOrDefault((reference, name)) : name;
        if (expression is null || !Assignable.IsMatch(expression)) { return null; }

        // Where subprograms have variables of their own, the main program's or the subprogram's whose table it is. Only
        // the first is kept for another session, as an edit to the program moves the tables.
        string scope = "";
        if (BasicRuntime?.Scopes is [.., var main] scopes)
        {
            BasicScope? caller = reference != 0 ? _basicScopes.GetValueOrDefault(reference) : FrameScope(frameId);
            int table = (caller ?? scopes[0]).Table;
            scope = (table == main.Table ? MainScope : table.ToString("X4", CultureInfo.InvariantCulture)) + ScopeEnd;
        }

        // BBC BASIC's names keep their case: count is not COUNT, a word of its own.
        string watched = Basic is BbcBasicDialect ? expression.Trim() : expression.ToUpperInvariant();
        return new JsonObject
        {
            ["dataId"] = $"{BasicDataPrefix}{scope}{watched}",
            ["description"] = $"{expression} (BASIC)",
            ["accessTypes"] = new JsonArray("write"),
            ["canPersist"] = scope.Length == 0 || scope.StartsWith(MainScope, StringComparison.Ordinal)
        };
    }

    // Adds a data breakpoint on a BASIC variable, which the run checks as each statement starts.
    private void WatchBasic(BreakpointState state, string id)
    {
        string expression = id[BasicDataPrefix.Length..];
        string? scope = null;
        if (expression.IndexOf(ScopeEnd) is > 0 and int end)
        {
            scope = expression[..end];
            expression = expression[(end + 1)..];
        }

        state.Location = $"BASIC {expression} changes";
        _basicWatches.Add((state, expression, scope));
        if (WatchValue(expression, scope) is { } value) { _basicWatchValues[state] = value; }
    }

    // A watched variable's value; null for one of a subprogram that neither runs nor called the one that does.
    private string? WatchValue(string expression, string? scope)
    {
        if (_target is null || BasicRuntime is not { Dialect: not null } basic) { return ""; }
        BasicScope? named = null;
        if (basic.Scopes is [.., var main] scopes)
        {
            named = scope is null or MainScope
                ? main
                : scopes.FirstOrDefault(active => active.Table.ToString("X4", CultureInfo.InvariantCulture) == scope);

            if (named is null) { return null; }
        }

        try
        {
            return InScope(named, () => Evaluator.Format(Evaluator.Evaluate(expression)));
        }
        catch (FormatException exception)
        {
            return exception.Message;
        }
    }

    // The watched variables that changed in the statement that just ran, as a stop.
    private bool BasicWatchStops()
    {
        List<int> ids = [];
        string? description = null;
        foreach ((BreakpointState state, string expression, string? scope) in _basicWatches)
        {
            if (WatchValue(expression, scope) is not { } now) { continue; }
            bool known = _basicWatchValues.TryGetValue(state, out string? before);
            if (now == before) { continue; }
            _basicWatchValues[state] = now;
            if (!known) { continue; }
            state.Hits++;
            if (state.HitTest is { } test && !test.Matches(state.Hits)) { continue; }
            ids.Add(state.Id);
            description ??= $"{expression} changed from {before} to {now}.";
        }

        if (ids.Count == 0) { return false; }
        Stopped("data breakpoint", [.. ids], description, threadId: BasicThread);
        return true;
    }

    // Whether a BASIC breakpoint counts this hit: its condition holds, as a BASIC expression, and its hit count says
    // to stop; a logpoint writes its message, with {expression} as BASIC values, and does not stop.
    private bool BasicTriggers(BreakpointState state, out string? error)
    {
        error = null;
        if (state.Condition is { } condition)
        {
            try
            {
                if (!BasicEvaluator.IsTrue(Evaluator.Evaluate(condition), Basic)) { return false; }
            }
            catch (FormatException exception)
            {
                error = $"The breakpoint condition '{condition}' failed: {exception.Message}";
                state.Hits++;
                return true;
            }
        }

        state.Hits++;
        if (state.HitTest is { } test && !test.Matches(state.Hits)) { return false; }
        if (state.LogMessage is not { } message) { return true; }
        JsonObject output = new JsonObject { ["category"] = "console", ["output"] = $"{BasicInterpolate(message)}\n" };
        if (state.Line is { } line)
        {
            output["source"] = new JsonObject
            {
                ["name"] = line.Path[(line.Path.LastIndexOf('/') + 1)..],
                ["path"] = line.Path
            };

            output["line"] = line.Line;
        }

        Log(output);
        return false;
    }

    // Fills a BASIC logpoint's {expression} placeholders: strings as their text, numbers as PRINT writes them.
    private string BasicInterpolate(string message)
    {
        using ValueStringBuilder text = new(stackalloc char[256]);
        BasicEvaluator evaluator = Evaluator;
        for (int index = 0; index < message.Length; index++)
        {
            char character = message[index];
            if (character is '{' or '}' && index + 1 < message.Length && message[index + 1] == character)
            {
                text.Append(character);
                index++;
                continue;
            }

            int end = character == '{' ? message.IndexOf('}', index + 1) : -1;
            if (end < 0)
            {
                text.Append(character);
                continue;
            }

            string expression = message[(index + 1)..end];
            try
            {
                BasicResult result = evaluator.Evaluate(expression);
                text.Append(result.Value.Text is { } bytes ? Encoding.ASCII.GetString(bytes) : evaluator.Format(result));
            }
            catch (FormatException exception)
            {
                text.Append($"<{exception.Message}>");
            }

            index = end;
        }

        return text.ToString();
    }

    [GeneratedRegex(@"^\s*DEF\s*FN\s*(?<name>[A-Z][A-Z0-9]*)\s*\(\s*(?<parameter>[A-Z][A-Z0-9]*)\s*\)\s*=(?<body>.*)$", RegexOptions.IgnoreCase)]
    private static partial Regex Definition();

    // BBC BASIC's DEF FN: a name of letters, digits, _, @ and £ (&60) straight after FN, and an optional parameter
    // that may end in % or $, or be @%.
    [GeneratedRegex(@"^\s*DEF\s*FN(?<name>[A-Za-z0-9_@\x60]+)\s*(\(\s*(?<parameter>@%|[A-Za-z_\x60][A-Za-z0-9_\x60]*[$%]?)\s*\))?\s*=(?<body>.*)$")]
    private static partial Regex BbcDefinition();

    // TI BASIC's DEF: a name as a variable's, and an optional parameter.
    [GeneratedRegex(@"^\s*DEF\s*(?<name>[A-Z@\[\]\\_][A-Z0-9@\[\]\\_]*\$?)\s*(\(\s*(?<parameter>[A-Z@\[\]\\_][A-Z0-9@\[\]\\_]*\$?)\s*\))?\s*=(?<body>.*)$")]
    private static partial Regex TiDefinition();

    [GeneratedRegex(@"^\s*(?<name>[A-Za-z@\[\]\\_][A-Za-z0-9@\[\]\\_]*\$?)\s*(\((?<subscripts>[^()]*)\))?\s*$")]
    private static partial Regex TiAssignable();

    [GeneratedRegex(@"^\s*(?<name>[A-Za-z][A-Za-z0-9]*[$%!#]?)\s*(\((?<subscripts>[^()]*)\))?\s*$")]
    private static partial Regex MicrosoftAssignable();

    // BBC BASIC's names: @%, or a letter, _ or £ (&60), then letters, digits, _ and £, and % or $; an array's bracket
    // follows the name straight away.
    [GeneratedRegex(@"^\s*(?<name>@%|[A-Za-z_\x60][A-Za-z0-9_\x60]*[$%]?)(\((?<subscripts>[^()]*)\))?\s*$")]
    private static partial Regex BbcAssignable();

    [GeneratedRegex(@"^\s*(?<name>[A-Za-z][A-Za-z0-9.]*[$%&]?)\s*(\((?<subscripts>[^()]*)\))?\s*$")]
    private static partial Regex BusinessAssignable();

    [GeneratedRegex(@"^\s*(?<name>[A-Za-z][A-Za-z0-9.]*[$%!#]?)\s*(\((?<subscripts>[^()]*)\))?\s*$")]
    private static partial Regex MbasicAssignable();

    // A variable or array element that can be set: Business BASIC's names hold periods and may end in & for a long
    // integer, MBASIC's and Locomotive BASIC's hold periods, and BBC BASIC's hold _ and £ and may be @%.
    private Regex Assignable
    {
        get
        {
            if (BasicRuntime?.Dialect == BasicDialect.BusinessBasic) { return BusinessAssignable(); }
            if (BasicRuntime?.Dialect is BbcBasicDialect) { return BbcAssignable(); }
            if (BasicRuntime?.Dialect is TiBasicDialect) { return TiAssignable(); }
            return BasicRuntime?.Dialect is MbasicDialect or LocomotiveBasicDialect ? MbasicAssignable() : MicrosoftAssignable();
        }
    }
}
