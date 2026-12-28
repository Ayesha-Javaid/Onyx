param([string]$Port="COM3")
$p = [System.IO.Ports.SerialPort]::new($Port,1000000,'None',8,'One')
$p.ReadTimeout=1500
try {
    $p.Open()
    Start-Sleep -Milliseconds 200
    $p.DiscardInBuffer()
    [byte[]]$bytes=0..255
    $p.Write($bytes,0,256)
    foreach ($b in $bytes) {
        $received=$p.ReadByte()
        if ($received -ne $b) {throw "Expected $b received $received"}
    }
    "PASS 256 bytes echoed on $Port"
} finally { $p.Dispose() }
