// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Basic;
using Retrocore.Hosting;
using Retrocore.Machines.Ti99;

namespace Retrocore.Desktop;

/// <content>
///  The machine's BASIC program, for its editor: reading it, putting another in its place, and running and stopping it.
/// </content>
internal sealed partial class MachineHost
{
    // How long the machine has to break a program, and then to show its prompt.
    private const double BreakSeconds = 0.75;
    private const double PromptSeconds = 0.1;

    // How much of the stack is searched for the command loop, and how long its code is at most.
    private const int StackDepth = 64;
    private const int CommandLoopLength = 0x50;

    private bool _hasBasicSource;

    /// <summary>
    ///  Gets whether the machine can have a BASIC whose program is edited, in memory now or not.
    /// </summary>
    internal bool HasBasic
    {
        get { using (Gate()) { return BasicRuntime is not null; } }
    }

    private IBasicRuntime? BasicRuntime => _target.Runtimes.OfType<IBasicRuntime>().FirstOrDefault();

    /// <summary>
    ///  Reads the BASIC program in memory.
    /// </summary>
    /// <param name="known">The version whose text the caller has, which is not read again.</param>
    /// <returns>The program, or null while the machine is off or has no BASIC in memory.</returns>
    internal BasicNow? BasicProgramNow(string? known = null)
    {
        using (Gate())
        {
            if (!_started || BasicRuntime is not { } basic) { return null; }
            ReadBasicSource();
            if (basic.Dialect is not { } dialect) { return null; }
            bool runs = Runs(basic);
            if (!basic.ProgramPagedIn)
            {
                return new(dialect.Name, dialect.DisplayName, "", "", runs, BasicProgramStore.AwayMessage);
            }

            string version = "none";
            string text = "";
            string? problem = null;
            try
            {
                version = Store(_target, basic).Version();
                if (version != known) { text = BasicProgram.Read(dialect, basic.Memory).ToText(); }
            }
            catch (InvalidDataException exception)
            {
                problem = version == "none" ? "BASIC isn't at its prompt yet" : exception.Message;
            }

            return new(dialect.Name, dialect.DisplayName, text, version, runs, problem);
        }
    }

    /// <summary>
    ///  Puts a program in place of the one in memory. A program that runs is stopped.
    /// </summary>
    /// <param name="text">The program's text.</param>
    /// <param name="problems">What is wrong with the text.</param>
    /// <returns>The version of the program in memory then, or null when the text has errors.</returns>
    /// <exception cref="InvalidOperationException">It doesn't fit, or BASIC can't take it now.</exception>
    internal string? StoreBasic(string text, out IReadOnlyList<BasicDiagnostic> problems)
    {
        using (Gate())
        {
            if (!_started || BasicRuntime is not { Dialect: { } dialect } basic)
            {
                throw new InvalidOperationException("The machine has no BASIC in memory.");
            }

            if (_stopped is not null)
            {
                throw new InvalidOperationException("The machine has crashed. Reset it first.");
            }

            BasicParseResult parsed = BasicProgram.Parse(text, dialect);
            problems = parsed.Diagnostics;
            if (parsed.Dialect is { } named && named.Name != dialect.Name)
            {
                string wrong = $"The machine runs {dialect.DisplayName}, not {named.DisplayName}.";
                problems = [new(0, BasicSeverity.Error, wrong)];
                return null;
            }

            if (parsed.Program is not { } program) { return null; }

            // What still waits to be typed was for the program that goes.
            ClearTyping();
            if (!basic.InDirectMode && basic.Rom is null) { BreakProgram(basic); }
            BasicProgramStore store = Store(_target, basic);
            if (store.Store(program))
            {
                // What is typed next, such as RUN, is for the prompt, which BASIC has still to come to.
                ulong end = _target.MachineTicks + (ulong)(_target.MachineHertz * PromptSeconds);
                while (_target.MachineTicks < end || !_target.Processor.IsInstructionBoundary)
                {
                    _target.Processor.StepCycle();
                }
            }

            return store.Version();
        }
    }

    /// <summary>
    ///  Types what runs the program in memory.
    /// </summary>
    internal void RunBasic()
    {
        // The Spectrums' and the ZX81's R key is RUN at the start of a line.
        Type(KeyMapName is "spectrum" or "zx81" ? "r\n" : "RUN\n");
    }

    /// <summary>
    ///  Presses the key that breaks a BASIC program, as often as it takes.
    /// </summary>
    internal void StopBasic()
    {
        using (Gate())
        {
            ClearTyping();
            foreach (int code in BreakKeys(KeyMapName)) { _typing.Enqueue(code); }
        }
    }

    // The codes of the keys that break a program: Control-C, or the machine's own BREAK, STOP or CLEAR.
    private static int[] BreakKeys(string machine) => machine switch
    {
        "trs80-model1" or "trs80-model3" or "coco" or "dragon" => [1],
        "trs80-model100" => [140],
        "atari800" => [AtariDebugTarget.BreakKey],
        "ti99-4a" => [Ti99Typing.ClearKey],
        "bbc" => [27],

        // The first ESC pauses it.
        "cpc" => [27, 27],
        _ => [3],
    };

    // Whether BASIC runs the program. Microsoft's BASICs keep the line they stopped in as the current one until the next
    // command, so that alone doesn't say it: at the prompt, the command loop's call that reads a line is on the stack.
    private bool Runs(IBasicRuntime basic) => !basic.InDirectMode && !(basic.Rom is { } rom && AwaitsCommand(basic.Memory, rom));

    private bool AwaitsCommand(IBasicMemory memory, BasicRom rom)
    {
        IDebugProcessor processor = _target.Processor;
        bool pageOne = processor.StackMask == 0xFF;
        bool bigEndian = KeyMapName is "coco" or "dragon";
        int first = pageOne ? 0x101 + processor.StackPointer : processor.StackPointer;
        int last = Math.Min(first + StackDepth, pageOne ? 0x1FF : 0xFFFF);
        for (int address = first; address < last; address++)
        {
            byte one = memory.Read(address);
            byte two = memory.Read(address + 1);
            int place = bigEndian ? (one << 8) | two : (two << 8) | one;
            if (place >= rom.Prompt && place < rom.Prompt + CommandLoopLength) { return true; }
        }

        return false;
    }

    // Reads the source of the machine's BASIC, once, for where its command loop is. The machine waits meanwhile, for up to
    // half a second.
    private void ReadBasicSource()
    {
        if (_hasBasicSource) { return; }
        _hasBasicSource = true;
        _target.Program.AddSdkModules(new DebugInfo(), directory: null);
    }

    // Breaks the running program with the machine's own key, as its person would, and runs the machine on to BASIC's
    // prompt, for a BASIC whose addresses aren't known.
    private void BreakProgram(IBasicRuntime basic)
    {
        foreach (int code in BreakKeys(KeyMapName))
        {
            _target.Input.Key(code);
            if (RunToPrompt(basic, BreakSeconds)) { return; }
        }

        // Some BASICs take the key at INPUT only with the line it is in.
        _target.Input.Key('\r');
        if (RunToPrompt(basic, BreakSeconds)) { return; }
        throw new InvalidOperationException("The program didn't stop for the machine's break key. Stop it, then sync again.");
    }

    // Runs the machine until BASIC is at its prompt, for at most so long of the machine's time.
    private bool RunToPrompt(IBasicRuntime basic, double seconds)
    {
        ulong end = _target.MachineTicks + (ulong)(_target.MachineHertz * seconds);
        while (_target.MachineTicks < end)
        {
            _target.Processor.StepCycle();
            if (!_target.Processor.IsInstructionBoundary || !basic.InDirectMode || !basic.ProgramPagedIn) { continue; }

            // It has still to say so, and to wait for a line.
            end = _target.MachineTicks + (ulong)(_target.MachineHertz * PromptSeconds);
            while (_target.MachineTicks < end || !_target.Processor.IsInstructionBoundary)
            {
                _target.Processor.StepCycle();
            }

            return basic.InDirectMode;
        }

        return false;
    }

    // The ROM's addresses are the source's that the machine's ROM was built from.
    private static BasicProgramStore Store(IDebugTarget target, IBasicRuntime basic) => new(target, basic, _ => basic.PagedIn);
}
