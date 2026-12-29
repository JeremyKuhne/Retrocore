// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;

namespace Retrocore.Hosting;

internal sealed partial class JupiterAceDebugTarget
{
    private IReadOnlyList<IDebugProcessor>? _processors;
    private IReadOnlyList<DebugMemoryBank>? _banks;

    /// <summary>
    ///  Gets FORTH's view, or null when the ROM isn't the one that the SDK's source assembles to.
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

    // Makes FORTH's thread, and adds the names of the words in RAM and then the ROM's source, whose names those hide.
    private void AddForth(DebugInfo debug, (SourceMapModule Module, AssemblyResult Assembly)? rom)
    {
        if (rom is not { } source) { return; }
        JupiterAceDictionary dictionary = new(Peek, source.Assembly.Symbols, source.Module.Labels);
        if (Forth is null)
        {
            Forth = new(this, source.Assembly.Symbols, dictionary);
            _processors = [this, Forth];
            _banks = [Forth.Bank];
        }

        debug.Add(new JupiterAceWordsModule(dictionary, RamEnd));
        debug.Add(source.Module);
    }
}
