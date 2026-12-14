# Serves the component catalog (api/products.json + api/images) to the app
# during development, at http://localhost:8099/products.json
#
#   powershell -ExecutionPolicy Bypass -File tool/catalog_server.ps1
#
# * Emulator: the app uses http://10.0.2.2:8099 (the computer).
# * Phone over USB: "adb reverse" maps the phone's localhost:8099 to this
#   computer, which this script sets up for every connected phone.
# Keep this window open while the app runs; press Ctrl+C to stop.

$root = Split-Path -Parent $PSScriptRoot
$adb = Join-Path $env:LOCALAPPDATA 'Android\Sdk\platform-tools\adb.exe'

if (Test-Path $adb) {
    $devices = & $adb devices | Select-String -Pattern '\tdevice$' | ForEach-Object { ($_ -split "`t")[0] }
    foreach ($d in $devices) {
        if ($d -notlike 'emulator-*') {
            & $adb -s $d reverse tcp:8099 tcp:8099 | Out-Null
            Write-Output "adb reverse set up for phone $d"
        }
    }
}

Write-Output "Catalog: http://localhost:8099/products.json  (Ctrl+C to stop)"
python -m http.server 8099 --directory (Join-Path $root 'api')
