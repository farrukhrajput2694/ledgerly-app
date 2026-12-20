param([int]$Port = 8000)

$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$ip = Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
      Where-Object { $_.IPAddress -notlike '127.*' -and $_.IPAddress -notlike '169.254.*' } |
      Select-Object -First 1 -ExpandProperty IPAddress

Write-Host "Ledgerly is running."
if ($ip) { Write-Host "Open on your phone: http://$ip`:$Port" }
Write-Host "Open on this PC:    http://localhost:$Port"
Write-Host "Press Ctrl+C to stop."
Write-Host ""

function Get-ContentType([string]$file) {
  switch ([IO.Path]::GetExtension($file).ToLowerInvariant()) {
    '.html'       { return 'text/html; charset=utf-8' }
    '.js'         { return 'application/javascript; charset=utf-8' }
    '.webmanifest'{ return 'application/manifest+json' }
    '.json'       { return 'application/json; charset=utf-8' }
    '.svg'        { return 'image/svg+xml' }
    '.png'        { return 'image/png' }
    '.css'        { return 'text/css; charset=utf-8' }
    default       { return 'application/octet-stream' }
  }
}

$listener = [System.Net.Sockets.TcpListener]::new([System.Net.IPAddress]::Any, $Port)
$listener.Start()

try {
  while ($true) {
    $client = $listener.AcceptTcpClient()
    try {
      $stream = $client.GetStream()
      $reader = New-Object IO.StreamReader($stream)
      $line = $reader.ReadLine()
      while (($h = $reader.ReadLine()) -ne $null -and $h -ne '') { }

      $path = 'index.html'
      if ($line) {
        $parts = $line.Split(' ')
        if ($parts.Length -gt 1) {
          $raw = [Uri]::UnescapeDataString($parts[1].Split('?')[0]).TrimStart('/')
          if ($raw) { $path = $raw -replace '/', '\' }
        }
      }

      $file = [IO.Path]::GetFullPath((Join-Path $root $path))
      if (-not $file.StartsWith($root, [StringComparison]::OrdinalIgnoreCase) -or
          -not (Test-Path $file -PathType Leaf)) {
        $bytes = [Text.Encoding]::UTF8.GetBytes('Not found')
        $head = "HTTP/1.1 404 Not Found`r`nContent-Type: text/plain`r`nContent-Length: $($bytes.Length)`r`nConnection: close`r`n`r`n"
        $hb = [Text.Encoding]::ASCII.GetBytes($head)
        $stream.Write($hb, 0, $hb.Length); $stream.Write($bytes, 0, $bytes.Length); $stream.Flush()
        continue
      }

      $bytes = [IO.File]::ReadAllBytes($file)
      $ct = Get-ContentType $file
      $head = "HTTP/1.1 200 OK`r`nContent-Type: $ct`r`nContent-Length: $($bytes.Length)`r`nCache-Control: no-store`r`nConnection: close`r`n`r`n"
      $hb = [Text.Encoding]::ASCII.GetBytes($head)
      $stream.Write($hb, 0, $hb.Length)
      $stream.Write($bytes, 0, $bytes.Length)
      $stream.Flush()
    } catch {
      # Ignore broken pipes from browsers that cancel requests.
    } finally {
      $client.Close()
    }
  }
} finally {
  $listener.Stop()
}
