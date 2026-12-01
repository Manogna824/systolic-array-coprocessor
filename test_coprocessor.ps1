# PowerShell Native Hardware Test for Zybo Z7-10 4x4 Systolic Coprocessor
# Communication: COM14 @ 115200 Baud, 8N1

param(
    [string]$PortName = "COM14"
)

Write-Host "=========================================================" -ForegroundColor Cyan
Write-Host " Zybo Z7-10 4x4 Systolic Coprocessor Hardware Test" -ForegroundColor Cyan
Write-Host " Port: $PortName | Baud: 115200" -ForegroundColor Cyan
Write-Host "=========================================================" -ForegroundColor Cyan

# Check available COM ports if specified port is not present
$availablePorts = [System.IO.Ports.SerialPort]::GetPortNames()
if ($availablePorts -notcontains $PortName) {
    Write-Host "`n[WARNING] Specified port '$PortName' was not found!" -ForegroundColor Yellow
    Write-Host "Available COM ports on system: $($availablePorts -join ', ')" -ForegroundColor Yellow
    if ($availablePorts.Count -gt 0) {
        $PortName = $availablePorts[0]
        Write-Host "Switching automatically to active port: $PortName" -ForegroundColor Green
    } else {
        Write-Host "Error: No active COM ports found. Please connect Zybo Z7-10 board via USB-UART cable." -ForegroundColor Red
        exit
    }
}

# 1. Define 4x4 Test Matrices
$MatrixA = @(
     2, -1,  0,  3,
    -4,  5, -2,  1,
     0,  3,  4, -2,
     1, -2,  3,  5
)

$MatrixB = @(
    -3,  2,  1,  0,
     4, -1,  3,  2,
     2,  0, -4,  1,
    -1,  3,  0, -2
)

$ExpectedC = @(
     -7,  14,  -1,  -8,
     27, -16,   7,  16,
     22,   3,  -7,  14,
     -4,  19, -21,   4
)

# 2. Pack 32 bytes (Matrix A 16 bytes + Matrix B 16 bytes)
[byte[]]$TxBytes = New-Object byte[] 32
for ($i = 0; $i -lt 16; $i++) {
    $TxBytes[$i] = [byte]($MatrixA[$i] -band 0xFF)
    $TxBytes[$i + 16] = [byte]($MatrixB[$i] -band 0xFF)
}

# 3. Open Serial Port
Write-Host "`nConnecting to $PortName..." -ForegroundColor Yellow
$port = New-Object System.IO.Ports.SerialPort $PortName, 115200, ([System.IO.Ports.Parity]::None), 8, ([System.IO.Ports.StopBits]::One)
$port.ReadTimeout = 3000
$port.WriteTimeout = 3000

try {
    $port.Open()
    Start-Sleep -Milliseconds 200

    # Purge existing buffers
    $port.DiscardInBuffer()
    $port.DiscardOutBuffer()

    # Transmit 32 bytes
    Write-Host "Sending 32 matrix bytes to FPGA..." -ForegroundColor Yellow
    $port.Write($TxBytes, 0, 32)

    # Receive 40 bytes response
    Write-Host "Waiting for 40 bytes hardware result matrix from Zybo Z7-10..." -ForegroundColor Yellow
    [byte[]]$RxBytes = New-Object byte[] 40
    $bytesRead = 0
    $startTime = [DateTime]::Now

    while ($bytesRead -lt 40) {
        if (([DateTime]::Now - $startTime).TotalSeconds -gt 3) {
            throw "Timeout waiting for 40 response bytes from FPGA! Received $bytesRead/40 bytes."
        }
        if ($port.BytesToRead -gt 0) {
            $read = $port.Read($RxBytes, $bytesRead, 40 - $bytesRead)
            $bytesRead += $read
        }
        Start-Sleep -Milliseconds 10
    }

    # 4. Unpack 40 bytes (320 bits) into 16 x 20-bit signed integers
    # Convert 40 bytes into bit array
    $bitArray = New-Object bool[] 320
    for ($b = 0; $b -lt 40; $b++) {
        for ($bit = 0; $bit -lt 8; $bit++) {
            $bitArray[$b * 8 + $bit] = (($RxBytes[$b] -band (1 -shl $bit)) -ne 0)
        }
    }

    $HwMatrixC = New-Object int[] 16
    for ($idx = 0; $idx -lt 16; $idx++) {
        [int]$val20 = 0
        for ($bit = 0; $bit -lt 20; $bit++) {
            if ($bitArray[$idx * 20 + $bit]) {
                $val20 = $val20 -bor (1 -shl $bit)
            }
        }
        # Sign extension for 20-bit signed integer
        if (($val20 -band (1 -shl 19)) -ne 0) {
            $val20 = $val20 - (1 -shl 20)
        }
        $HwMatrixC[$idx] = $val20
    }

    # 5. Display Formatted Matrices
    Write-Host "`n--- HARDWARE RESULT MATRIX C (From Zybo Z7-10) ---" -ForegroundColor Green
    for ($r = 0; $r -lt 4; $r++) {
        Write-Host ([string]::Format(" Row {0}: [{1,5}, {2,5}, {3,5}, {4,5}]", `
            $r, $HwMatrixC[$r*4 + 0], $HwMatrixC[$r*4 + 1], $HwMatrixC[$r*4 + 2], $HwMatrixC[$r*4 + 3])) -ForegroundColor Green
    }

    Write-Host "`n--- EXPECTED GOLDEN MATRIX C ---" -ForegroundColor Cyan
    for ($r = 0; $r -lt 4; $r++) {
        Write-Host ([string]::Format(" Row {0}: [{1,5}, {2,5}, {3,5}, {4,5}]", `
            $r, $ExpectedC[$r*4 + 0], $ExpectedC[$r*4 + 1], $ExpectedC[$r*4 + 2], $ExpectedC[$r*4 + 3])) -ForegroundColor Cyan
    }

    # 6. Verify Match
    $match = $true
    for ($i = 0; $i -lt 16; $i++) {
        if ($HwMatrixC[$i] -ne $ExpectedC[$i]) {
            $match = $false
            break
        }
    }

    if ($match) {
        Write-Host "`n=========================================================" -ForegroundColor Green
        Write-Host " SUCCESS: Hardware output matches Golden Reference 100%!" -ForegroundColor Green
        Write-Host "=========================================================" -ForegroundColor Green
    } else {
        Write-Host "`n[MISMATCH] Hardware output differs from golden reference!" -ForegroundColor Red
    }

} catch {
    Write-Host "`nError: $_" -ForegroundColor Red
} finally {
    if ($port.IsOpen) {
        $port.Close()
    }
}

