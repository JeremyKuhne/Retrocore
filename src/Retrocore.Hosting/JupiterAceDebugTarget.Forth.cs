// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Machines.JupiterAce;

namespace Retrocore.Hosting;

internal sealed partial class JupiterAceDebugTarget
{
    private IReadOnlyList<IDebugProcessor>? _processors;
    private IReadOnlyList<DebugMemoryBank>? _banks;

    /// <summary>
    ///  Gets FORTH's view, or null when the ROM isn't the one that the SDK has the names of.
    /// </summary>
    internal JupiterAceForthProcessor? Forth { get; private set; }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The Z80, then <see cref="Forth"/>.
    ///  </para>
    /// </remarks>
    public override IReadOnlyList<IDebugProcessor> Processors => _processors ?? base.Processors;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   FORTH's address space, <c>forth</c>, with <see cref="Forth"/>.
    ///  </para>
    /// </remarks>
    public override IReadOnlyList<DebugMemoryBank> Banks => _banks ?? base.Banks;

    /// <inheritdoc/>
    public override void Reset()
    {
        base.Reset();
        Forth?.Forget();
    }

    /// <summary>
    ///  Starts FORTH and has it compile a source file, and types the lines that start the program.
    /// </summary>
    /// <param name="path">The file.</param>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <param name="poll">Runs before each line, and throws to stop.</param>
    /// <returns>The file's lines.</returns>
    /// <exception cref="ArgumentException">
    ///  The ROM isn't the one that the SDK has the names of, or doesn't come to wait for a line.
    /// </exception>
    /// <exception cref="InvalidDataException">The file has an error, which the message gives with its line.</exception>
    /// <exception cref="IOException">The file doesn't read.</exception>
    internal JupiterAceForthModule Compile(string path, string? directory, Action poll)
    {
        if (JupiterAceSdkModules.Names(directory, _machine) is not { } rom)
        {
            throw new ArgumentException("forth needs the Jupiter Ace's own ROM, the one the SDK has the names of.");
        }

        if (!WaitForForth(LongestStart * JupiterAceMachine.ClockHertz))
        {
            throw new ArgumentException("forth needs FORTH, which doesn't wait for a line.");
        }

        JupiterAceForthCompiler compiler = new(
            this,
            new(Peek, rom.Assembly.Symbols, rom.Module.Labels),
            rom.Assembly.Symbols,
            path,
            poll);

        JupiterAceForthModule module = compiler.Compile();
        _machine.Bus.Typing.TypeLines(compiler.Rest, () => compiler.IsAtEmptyLine);
        return module;
    }

    // Makes FORTH's thread from the ROM's own names, and adds those of the words in RAM and then the ROM's module, whose names
    // those hide.
    private void AddForth(DebugInfo debug, (SourceMapModule Module, AssemblyResult Assembly)? names, SourceMapModule? rom)
    {
        if (names is { } own)
        {
            JupiterAceDictionary dictionary = new(Peek, own.Assembly.Symbols, own.Module.Labels);
            if (Forth is null)
            {
                Forth = new(this, own.Assembly.Symbols, dictionary);
                _processors = [this, Forth];
                _banks = [Forth.Bank];
            }

            debug.Add(new JupiterAceWordsModule(dictionary, RamEnd));
        }

        if (rom is not null) { debug.Add(rom); }
    }
}
