param([string]$Out = "C:\Users\Arthur\Documents\haydn-pma\cam-netconsole.txt")
$udp = New-Object System.Net.Sockets.UdpClient(6666)
$ep = New-Object System.Net.IPEndPoint([System.Net.IPAddress]::Any, 0)
$fs = [System.IO.File]::Create($Out)
$sw = New-Object System.IO.StreamWriter($fs)
$sw.AutoFlush = $true
while ($true) {
  try {
    $data = $udp.Receive([ref]$ep)
    $s = [System.Text.Encoding]::ASCII.GetString($data)
    $sw.Write($s)
  } catch {
    $sw.Write("`n[listener error] $($_.Exception.Message)`n")
  }
}
