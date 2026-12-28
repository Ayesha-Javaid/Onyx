param([Parameter(Mandatory=$true)][string]$Port)
$p = [System.IO.Ports.SerialPort]::new($Port,1000000,'None',8,'One')
$p.ReadTimeout = 3000
try {
    $p.Open()
    $p.DiscardInBuffer()
    $null = $p.ReadLine()
    1..50 | ForEach-Object {
        $line = $p.ReadLine().TrimEnd([char]13)
        if ($line -cne 'ONYX') { throw "Unexpected data: $line" }
        if ($_ -le 5) { Write-Host $line }
    }
    Write-Host 'PASS 50 consecutive ONYX lines'
} finally { $p.Dispose() }
