$ErrorActionPreference='SilentlyContinue'
$results = New-Object System.Collections.ArrayList
$jobs = @()
1..254 | ForEach-Object {
  $ip = "192.168.1.$_"
  $jobs += [System.Net.Sockets.TcpClient]::new()
}
# simpler sequential with short timeout using TcpClient BeginConnect
$found = @()
$tasks = @()
1..254 | ForEach-Object {
  $ip = "192.168.1.$_"
  $c = New-Object System.Net.Sockets.TcpClient
  try { $ar = $c.BeginConnect($ip, 22, $null, $null); $tasks += [pscustomobject]@{ip=$ip;c=$c;ar=$ar} } catch {}
}
Start-Sleep -Milliseconds 1500
foreach ($t in $tasks) {
  if ($t.c.Connected) { $found += $t.ip }
  $t.c.Close()
}
"open 22: " + ($found -join ' ')
