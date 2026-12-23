// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Controls;
using Avalonia.Media;
using Retrocore.Media;

namespace Retrocore.Desktop;

/// <summary>
///  A recording's sound along its length, as loud as it is at each place.
/// </summary>
internal sealed class SignalView : Control
{
    /// <summary>
    ///  Defines the brush of the sound.
    /// </summary>
    internal static readonly StyledProperty<IBrush?> SoundProperty = AvaloniaProperty.Register<SignalView, IBrush?>(nameof(Sound));

    static SignalView()
    {
        AffectsRender<SignalView>(SoundProperty);
        ClipToBoundsProperty.OverrideDefaultValue<SignalView>(defaultValue: true);
    }

    /// <summary>
    ///  Gets the brush of the sound.
    /// </summary>
    internal IBrush? Sound => GetValue(SoundProperty);

    /// <summary>
    ///  Gets the sound shown, or null for none.
    /// </summary>
    internal WaveSignal? Signal { get; private set; }

    /// <summary>
    ///  Shows a recording's sound.
    /// </summary>
    /// <param name="signal">The sound, or null for none.</param>
    internal void Show(WaveSignal? signal)
    {
        Signal = signal;
        InvalidateVisual();
    }

    /// <inheritdoc/>
    public override void Render(DrawingContext context)
    {
        if (Signal is not { } signal || Sound is not { } brush || Bounds.Width < 1) { return; }

        // The loudest place fills the height, so that a quiet recording shows as well.
        double loudest = Math.Max(1, signal.Parts.Max(part => Math.Max(Math.Abs((int)part.Low), Math.Abs((int)part.High))));
        double middle = Bounds.Height / 2;
        int columns = (int)Bounds.Width;
        for (int column = 0; column < columns; column++)
        {
            int first = (int)((long)column * signal.Parts.Count / columns);
            int end = Math.Max(first + 1, (int)((column + 1L) * signal.Parts.Count / columns));
            int lowest = signal.Parts[first].Low;
            int highest = signal.Parts[first].High;
            for (int part = first + 1; part < end; part++)
            {
                lowest = Math.Min(lowest, signal.Parts[part].Low);
                highest = Math.Max(highest, signal.Parts[part].High);
            }

            double top = Math.Min(middle - (highest / loudest * middle), Bounds.Height - 1);
            double bottom = middle - (lowest / loudest * middle);
            context.FillRectangle(brush, new Rect(column, top, 1, Math.Max(1, bottom - top)));
        }
    }
}
