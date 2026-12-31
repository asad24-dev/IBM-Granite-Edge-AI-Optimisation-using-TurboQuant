using System;
using System.ComponentModel;
using System.Diagnostics;
using System.Runtime.InteropServices;

// These counters are sampled together for an already identified server process.
public static class NativeResidencyMemory
{
    [StructLayout(LayoutKind.Sequential)]
    private struct ProcessMemoryCountersEx2
    {
        public uint Size;
        public uint PageFaultCount;
        public UIntPtr PeakWorkingSetSize;
        public UIntPtr WorkingSetSize;
        public UIntPtr QuotaPeakPagedPoolUsage;
        public UIntPtr QuotaPagedPoolUsage;
        public UIntPtr QuotaPeakNonPagedPoolUsage;
        public UIntPtr QuotaNonPagedPoolUsage;
        public UIntPtr PagefileUsage;
        public UIntPtr PeakPagefileUsage;
        public UIntPtr PrivateUsage;
        public UIntPtr PrivateWorkingSetSize;
        public ulong SharedCommitUsage;
    }

    [DllImport("psapi.dll", SetLastError = true)]
    private static extern bool GetProcessMemoryInfo(IntPtr process, ref ProcessMemoryCountersEx2 counters, uint size);

    [DllImport("psapi.dll", SetLastError = true)]
    private static extern bool EmptyWorkingSet(IntPtr process);

    [StructLayout(LayoutKind.Sequential)]
    private struct IoCounters
    {
        public ulong ReadOperations, WriteOperations, OtherOperations;
        public ulong ReadBytes, WriteBytes, OtherBytes;
    }

    [DllImport("kernel32.dll", SetLastError = true)]
    private static extern bool GetProcessIoCounters(IntPtr process, out IoCounters counters);

    public sealed class Snapshot
    {
        public ulong WorkingSetBytes { get; set; }
        public ulong PrivateWorkingSetBytes { get; set; }
        public ulong PrivateCommitBytes { get; set; }
        public uint PageFaultCount { get; set; }
        public ulong ReadTransferBytes { get; set; }
    }

    public static Snapshot Read(Process process)
    {
        var counters = new ProcessMemoryCountersEx2();
        counters.Size = (uint)Marshal.SizeOf(typeof(ProcessMemoryCountersEx2));
        if (!GetProcessMemoryInfo(process.Handle, ref counters, counters.Size))
            throw new Win32Exception(Marshal.GetLastWin32Error());
        if (!GetProcessIoCounters(process.Handle, out var io))
            throw new Win32Exception(Marshal.GetLastWin32Error());
        return new Snapshot {
            ReadTransferBytes = io.ReadBytes,
            WorkingSetBytes = counters.WorkingSetSize.ToUInt64(),
            PrivateWorkingSetBytes = counters.PrivateWorkingSetSize.ToUInt64(),
            PrivateCommitBytes = counters.PrivateUsage.ToUInt64(),
            PageFaultCount = counters.PageFaultCount
        };
    }

    public static void ClearWorkingSet(Process process)
    {
        if (!EmptyWorkingSet(process.Handle))
            throw new Win32Exception(Marshal.GetLastWin32Error());
    }
}
