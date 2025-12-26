# Debug only: what the game process is busy with.
param($Out)
$cdb = "C:\Program Files (x86)\Windows Kits\10\Debuggers\x64\cdb.exe"
"cdb present: $(Test-Path $cdb)" >> $Out
$n = 0; $last = 0
while ($true) {
	Start-Sleep 5
	$p = Get-Process | Where-Object { $_.Path -like "*\build\Windows\*" } | Select-Object -First 1
	if (!$p) { continue }
	$n++
	"{0:HH:mm:ss} pid={1} cpu={2:n1}s (+{3:n1}) threads={4} mem={5:n0}MB responding={6}" -f (Get-Date), $p.Id, $p.CPU, ($p.CPU - $last), $p.Threads.Count, ($p.WorkingSet64 / 1MB), $p.Responding >> $Out
	$last = $p.CPU
	if ($n % 4 -eq 0 -and (Test-Path $cdb)) { & $cdb -pv -p $p.Id -c "!runaway; ~*kc 16; q" >> "$Out.stacks.txt" }
}
