// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Ti99;

namespace Retrocore.Hosting;

// The UCSD p-System's p-machine, on a console with the P-Code card.
internal sealed partial class Ti99DebugTarget
{
    private IReadOnlyList<ILanguageRuntime>? _runtimes;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Its BASIC, then <see cref="PSystem"/>.
    ///  </para>
    /// </remarks>
    public override IReadOnlyList<ILanguageRuntime> Runtimes =>
        _runtimes ??= PSystem is { } pSystem ? [.. base.Runtimes, pSystem] : base.Runtimes;

    /// <summary>
    ///  Gets the p-System's p-machine, or null without the P-Code card.
    /// </summary>
    internal Ti99PSystemRuntime? PSystem => field ??=
        _machine.ExpansionBox?.Cards.OfType<Ti99PcodeCard>().FirstOrDefault() is { } card
            ? new(this, _machine, card)
            : null;
}
