using System;
using System.Threading;
using System.Windows.Threading;

namespace TranslateTurbo.App.Native;

public sealed class SingleInstanceService : IDisposable
{
    private const string MutexName = @"Local\TranslateTurbo.SingleInstance";
    private const string ReopenEventName = @"Local\TranslateTurbo.ReopenSignal";

    private Mutex? _mutex;
    private EventWaitHandle? _reopenEvent;
    private RegisteredWaitHandle? _registeredWait;

    public bool AcquireOrNotifyExisting(bool signalReopen)
    {
        _mutex = new Mutex(initiallyOwned: true, MutexName, out bool createdNew);
        if (createdNew)
            return true;

        _mutex.Dispose();
        _mutex = null;

        if (signalReopen)
        {
            try
            {
                using var existingEvent = EventWaitHandle.OpenExisting(ReopenEventName);
                existingEvent.Set();
            }
            catch
            {
                // Best-effort wakeup signal
            }
        }
        return false;
    }

    public void StartListeningForReopen(Dispatcher dispatcher, Action onReopen)
    {
        _reopenEvent = new EventWaitHandle(false, EventResetMode.AutoReset, ReopenEventName);
        _registeredWait = ThreadPool.RegisterWaitForSingleObject(
            _reopenEvent,
            (_, timedOut) =>
            {
                if (!timedOut)
                    dispatcher.BeginInvoke(onReopen);
            },
            null,
            Timeout.Infinite,
            executeOnlyOnce: false);
    }

    public void Dispose()
    {
        _registeredWait?.Unregister(null);
        _registeredWait = null;

        _reopenEvent?.Dispose();
        _reopenEvent = null;

        if (_mutex is not null)
        {
            try { _mutex.ReleaseMutex(); } catch { /* ignore */ }
            _mutex.Dispose();
            _mutex = null;
        }
    }
}
