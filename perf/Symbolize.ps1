# Names the functions behind "victory.exe+0x..." addresses of a crash stack, from the build's own
# victory.pdb, through Windows' dbghelp.dll. Read-only; nothing is downloaded.
#   powershell -File Symbolize.ps1 -Exe <path to victory.exe> -Offsets 0x2676d1,0x266b20
param([Parameter(Mandatory)][string]$Exe, [Parameter(Mandatory)][string[]]$Offsets)
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class Dbg {
    [DllImport("dbghelp.dll", SetLastError = true, CharSet = CharSet.Unicode)] public static extern bool SymInitializeW(IntPtr h, string path, bool invade);
    [DllImport("dbghelp.dll")] public static extern uint SymSetOptions(uint o);
    [DllImport("dbghelp.dll", SetLastError = true, CharSet = CharSet.Unicode)] public static extern ulong SymLoadModuleExW(IntPtr h, IntPtr file, string image, string module, ulong baseOfDll, uint size, IntPtr data, uint flags);
    [DllImport("dbghelp.dll", SetLastError = true)] public static extern bool SymFromAddrW(IntPtr h, ulong addr, out ulong disp, IntPtr sym);
    [DllImport("dbghelp.dll", SetLastError = true)] public static extern bool SymGetLineFromAddrW64(IntPtr h, ulong addr, out uint disp, IntPtr line);
    [DllImport("dbghelp.dll")] public static extern bool SymCleanup(IntPtr h);
}
'@
$exePath = (Resolve-Path $Exe).Path
$h = [IntPtr]0x5151
[void][Dbg]::SymSetOptions(0x2 -bor 0x10 -bor 0x4)   # undecorate, load lines, deferred loads
if (-not [Dbg]::SymInitializeW($h, (Split-Path $exePath -Parent), $false)) { "SymInitialize failed: $([Runtime.InteropServices.Marshal]::GetLastWin32Error())"; exit 1 }
$base = [uint64]0x140000000
$loaded = [Dbg]::SymLoadModuleExW($h, [IntPtr]::Zero, $exePath, $null, $base, 0, [IntPtr]::Zero, 0)
if ($loaded -eq 0) { "SymLoadModuleEx failed: $([Runtime.InteropServices.Marshal]::GetLastWin32Error())"; exit 1 }
$sym = [Runtime.InteropServices.Marshal]::AllocHGlobal(88 + 4096)
$line = [Runtime.InteropServices.Marshal]::AllocHGlobal(48)
foreach ($o in $Offsets) {
    $off = [Convert]::ToUInt64(($o -replace '^0x', ''), 16)
    for ($i = 0; $i -lt 88; $i += 4) { [Runtime.InteropServices.Marshal]::WriteInt32($sym, $i, 0) }
    [Runtime.InteropServices.Marshal]::WriteInt32($sym, 0, 88)
    [Runtime.InteropServices.Marshal]::WriteInt32($sym, 80, 2000)
    $disp = [uint64]0
    # one byte back for return addresses, so the call's own line is named
    $addr = $base + $off - 1
    if ([Dbg]::SymFromAddrW($h, $addr, [ref]$disp, $sym)) {
        $len = [Runtime.InteropServices.Marshal]::ReadInt32($sym, 76)
        $name = [Runtime.InteropServices.Marshal]::PtrToStringUni([IntPtr]($sym.ToInt64() + 84), $len)
        $where = ''
        for ($i = 0; $i -lt 48; $i += 4) { [Runtime.InteropServices.Marshal]::WriteInt32($line, $i, 0) }
        [Runtime.InteropServices.Marshal]::WriteInt32($line, 0, 48)
        $ld = [uint32]0
        if ([Dbg]::SymGetLineFromAddrW64($h, $addr, [ref]$ld, $line)) {
            $ln = [Runtime.InteropServices.Marshal]::ReadInt32($line, 16)
            $fp = [Runtime.InteropServices.Marshal]::ReadIntPtr($line, 24)
            $file = [Runtime.InteropServices.Marshal]::PtrToStringUni($fp)
            $where = '  [{0}:{1}]' -f ($file -replace '^.*\\crates\\', 'crates\'), $ln
        }
        '+0x{0:x}  {1}{2}' -f $off, $name, $where
    }
    else { '+0x{0:x}  (no symbol: {1})' -f $off, [Runtime.InteropServices.Marshal]::GetLastWin32Error() }
}
[void][Dbg]::SymCleanup($h)
