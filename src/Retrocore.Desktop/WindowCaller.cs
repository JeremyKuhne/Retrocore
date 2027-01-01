// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia.Threading;
using System.Diagnostics;
using System.IO.Pipes;
using System.Runtime.InteropServices;
using System.Security.Cryptography;
using System.Text;
using Touki;

namespace Retrocore.Desktop;

/// <summary>
///  Brings the window that has a machine forward when another copy of the app is asked for the same machine.
/// </summary>
/// <remarks>
///  <para>
///   The window listens on a pipe named for the machine's id, which only the same user can open, for as long as it has the
///   machine. Whoever calls is told the window's process first, as Windows lets a program come forward only when the one
///   in front allows it.
///  </para>
/// </remarks>
internal sealed partial class WindowCaller : DisposableBase
{
    private static readonly TimeSpan s_wait = TimeSpan.FromSeconds(1);

    private readonly Action _called;
    private CancellationTokenSource? _listening;
    private string? _id;

    /// <summary>
    ///  Creates the window's side, which listens for no machine yet.
    /// </summary>
    /// <param name="called">What brings the window forward, on the UI thread.</param>
    internal WindowCaller(Action called) => _called = called;

    /// <summary>
    ///  Listens for the machine the window has now, in place of the one before.
    /// </summary>
    /// <param name="id">The machine's id, or null for none.</param>
    internal void Listen(string? id)
    {
        if (_id == id) { return; }
        _id = id;
        _listening?.Cancel();
        _listening?.Dispose();
        _listening = null;
        if (id is null) { return; }
        _listening = new();
        _ = Answer(NameOf(id), _called, _listening.Token);
    }

    /// <summary>
    ///  Asks the window that has a machine to come forward.
    /// </summary>
    /// <param name="id">The machine's id.</param>
    /// <returns>Whether one answered: none does for a machine that VS Code has.</returns>
    internal static async Task<bool> Call(string id)
    {
        try
        {
            using CancellationTokenSource late = new(s_wait);
            using NamedPipeClientStream pipe = new(".", NameOf(id), PipeDirection.InOut, PipeOptions.Asynchronous | PipeOptions.CurrentUserOnly);
            await pipe.ConnectAsync(late.Token).ConfigureAwait(continueOnCapturedContext: false);
            byte[] process = new byte[sizeof(int)];
            await pipe.ReadExactlyAsync(process, late.Token).ConfigureAwait(continueOnCapturedContext: false);
            if (OperatingSystem.IsWindows()) { _ = AllowSetForegroundWindow(BitConverter.ToInt32(process)); }
            await pipe.WriteAsync(new byte[1], late.Token).ConfigureAwait(continueOnCapturedContext: false);
            return true;
        }
        catch (Exception exception) when (IsExpected(exception))
        {
            return false;
        }
    }

    /// <inheritdoc/>
    protected override void Dispose(bool disposing)
    {
        if (disposing) { Listen(id: null); }
    }

    // Short, as macOS and Linux put the pipe in the temporary folder, and a socket's whole path has about 100 characters.
    private static string NameOf(string id) =>
        $"Retrocore.{Convert.ToHexStringLower(SHA256.HashData(Encoding.UTF8.GetBytes(id)).AsSpan(0, 8))}";

    private static bool IsExpected(Exception exception) =>
        exception is IOException or UnauthorizedAccessException or OperationCanceledException or TimeoutException or ArgumentException;

    private static async Task Answer(string name, Action called, CancellationToken stop)
    {
        while (!stop.IsCancellationRequested)
        {
            try
            {
                using NamedPipeServerStream pipe = new(
                    name,
                    PipeDirection.InOut,
                    maxNumberOfServerInstances: 1,
                    PipeTransmissionMode.Byte,
                    PipeOptions.Asynchronous | PipeOptions.CurrentUserOnly);

                await pipe.WaitForConnectionAsync(stop).ConfigureAwait(continueOnCapturedContext: false);
                using CancellationTokenSource late = CancellationTokenSource.CreateLinkedTokenSource(stop);
                late.CancelAfter(s_wait);
                await pipe.WriteAsync(BitConverter.GetBytes(Environment.ProcessId), late.Token).ConfigureAwait(continueOnCapturedContext: false);
                await pipe.ReadExactlyAsync(new byte[1], late.Token).ConfigureAwait(continueOnCapturedContext: false);
                Dispatcher.UIThread.Post(called);
            }
            catch (Exception exception) when (IsExpected(exception))
            {
                // The caller went away, or the window before is still letting go of the name.
                if (!stop.IsCancellationRequested)
                {
                    Trace.WriteLine($"No call for the window: {exception.Message}");
                    await Task.Delay(s_wait, CancellationToken.None).ConfigureAwait(continueOnCapturedContext: false);
                }
            }
        }
    }

    [LibraryImport("user32.dll")]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static partial bool AllowSetForegroundWindow(int process);
}
