# PDF Studio Pro - one-line installer for Windows 10/11
#
#   irm <this page's address>/install.ps1 | iex
#
# Downloads the newest installer from GitHub Releases, checks its SHA-512 against latest.yml,
# installs it for the current user (no admin password) and starts the app.
# Because the file is not downloaded through a browser, Windows doesn't show the "unknown publisher" warning.
& {
  $ErrorActionPreference = 'Stop'
  $ProgressPreference = 'SilentlyContinue'   # the progress bar makes downloads very slow in Windows PowerShell 5
  $repo = 'sadeshbawantha-art/pdf-studio-pro'
  $name = 'PDF Studio Pro'
  function Say($t, $c = 'Gray') { Write-Host $t -ForegroundColor $c }
  try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    $v = [Environment]::OSVersion.Version
    if ($v.Major -lt 10) { throw "$name needs Windows 10 or 11 (this PC has Windows $($v.Major).$($v.Minor))." }
    if (-not [Environment]::Is64BitOperatingSystem) { throw "$name needs 64-bit Windows." }

    Say ''
    Say "  $name - installer" Cyan
    Say '  Finding the newest version...'
    $rel = Invoke-RestMethod "https://api.github.com/repos/$repo/releases/latest" -Headers @{ 'User-Agent' = 'pdf-studio-pro-installer'; Accept = 'application/vnd.github+json' }
    $exe = $rel.assets | Where-Object { $_.name -like '*-Setup-*.exe' } | Select-Object -First 1
    $yml = $rel.assets | Where-Object { $_.name -eq 'latest.yml' } | Select-Object -First 1
    if (-not $exe) { throw 'The newest release has no Windows installer.' }
    $ver = $rel.tag_name -replace '^v', ''
    $out = Join-Path $env:TEMP $exe.name

    Say ("  Downloading {0} {1} ({2:N0} MB) - this can take a few minutes..." -f $name, $ver, ($exe.size / 1MB))
    $wc = New-Object Net.WebClient
    $wc.Headers.Add('User-Agent', 'pdf-studio-pro-installer')
    $wc.DownloadFile($exe.browser_download_url, $out)
    if ((Get-Item $out).Length -ne $exe.size) { throw 'The download was incomplete - please run the command again.' }

    if ($yml) {
      $text = $wc.DownloadString($yml.browser_download_url)
      $m = [regex]::Match($text, '(?m)^sha512:\s*(\S+)')
      if ($m.Success) {
        $sha = [Security.Cryptography.SHA512]::Create()
        $fs = [IO.File]::OpenRead($out)
        try { $hash = [Convert]::ToBase64String($sha.ComputeHash($fs)) } finally { $fs.Dispose() }
        if ($hash -ne $m.Groups[1].Value) { Remove-Item $out -Force; throw 'The downloaded file is damaged (checksum mismatch) - please run the command again.' }
        Say '  Checksum OK.' DarkGreen
      }
    }

    $running = Get-Process -Name $name -ErrorAction SilentlyContinue
    if ($running) {
      Say "  $name is open - please close it to continue (save your work first)." Yellow
      while (Get-Process -Name $name -ErrorAction SilentlyContinue) { Start-Sleep -Seconds 1 }
    }

    Say '  Installing...'
    $p = Start-Process -FilePath $out -ArgumentList '/S' -PassThru -Wait
    Remove-Item $out -Force -ErrorAction SilentlyContinue
    if ($p.ExitCode -ne 0) { throw "The installer stopped with code $($p.ExitCode)." }

    $app = @(
      (Join-Path $env:LOCALAPPDATA "Programs\$name\$name.exe"),
      (Join-Path $env:ProgramFiles "$name\$name.exe")
    ) | Where-Object { Test-Path $_ } | Select-Object -First 1
    Say ''
    Say "  Done! $name $ver is installed - find it in the Start menu." Green
    if ($app) { Start-Process -FilePath $app }
  } catch {
    Say ''
    Say "  Could not install $name`: $($_.Exception.Message)" Red
    Say "  You can also download the installer from https://github.com/$repo/releases/latest" Yellow
  }
}
