param(
    [Parameter(Mandatory=$true)][string]$File,
    [Parameter(Mandatory=$true)][string]$Dest,
    [string]$HostName = '172.16.42.1',
    [int]$Port = 23
)
# Copy a file to the phone's debug shell over telnet (PC -> phone only, so the
# Windows firewall does not matter): gzip + base64 here, decode there.
# Prints the sha256 of the copy on the phone and of the local file.
$ErrorActionPreference = 'Stop'
$File = (Resolve-Path -LiteralPath $File).Path
$raw = [IO.File]::ReadAllBytes($File)
$ms = New-Object IO.MemoryStream
$gz = New-Object IO.Compression.GZipStream($ms, [IO.Compression.CompressionMode]::Compress)
$gz.Write($raw, 0, $raw.Length); $gz.Close()
$b64 = [Convert]::ToBase64String($ms.ToArray())
$lines = for ($i = 0; $i -lt $b64.Length; $i += 76) { $b64.Substring($i, [Math]::Min(76, $b64.Length - $i)) }

$client = New-Object Net.Sockets.TcpClient($HostName, $Port)
$s = $client.GetStream()
$out = New-Object Text.StringBuilder
function Drain([int]$ms) {
    $end = (Get-Date).AddMilliseconds($ms); $buf = New-Object byte[] 8192
    while ((Get-Date) -lt $end) {
        if ($s.DataAvailable) { $n = $s.Read($buf, 0, $buf.Length); [void]$out.Append([Text.Encoding]::ASCII.GetString($buf, 0, $n)) }
        else { Start-Sleep -Milliseconds 20 }
    }
}
function Send([string]$t) { $b = [Text.Encoding]::ASCII.GetBytes($t + "`n"); $s.Write($b, 0, $b.Length) }

Drain 800
Send 'stty -echo; rm -f /tmp/push.b64'
Drain 300
# Append in batches so the pty input buffer never overflows.
for ($i = 0; $i -lt $lines.Count; $i += 40) {
    $chunk = $lines[$i..([Math]::Min($i + 39, $lines.Count - 1))] -join "`n"
    Send ("cat >> /tmp/push.b64 <<'EOF'`n" + $chunk + "`nEOF")
    Drain 150
}
[void]$out.Clear()
Send "base64 -d /tmp/push.b64 | gunzip > '$Dest' && rm /tmp/push.b64; echo PUSHED; sha256sum '$Dest'; stty echo"
Drain 3000
$client.Close()
$local = (Get-FileHash -Algorithm SHA256 -LiteralPath $File).Hash.ToLower()
($out.ToString() -split "`n" | Where-Object { $_ -match 'PUSHED|[0-9a-f]{64}' }) -join "`n"
"local  $local"
