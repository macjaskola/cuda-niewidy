<#
  !!!! FOR EDUCATIONAL PURPOSES ONLY !!!!

  Builds a LAB copy of an original Windows 11 x64 ISO whose Setup skips
  the TPM / Secure Boot / CPU / RAM checks.

  v2: does NOT mount boot.wim (no DISM, no "reg load"). It only adds an
  autounattend.xml file to the root of the ISO. 
  Setup stays interactive:
  you still choose language, edition and disk yourself.

  The source ISO is not modified.
  Needs: Windows ADK -> "Deployment Tools" (oscdimg.exe), approx. 20 GB free and unmodified ISO file of Windows 11 (works on 25H2 Windows 11 ISO downloaded directly from Microsoft)
  Example:
    .\New-Win11LabIso-v2.ps1 -SourceIso C:\ISO\Win11.iso -TargetIso C:\ISO\Win11_LAB.iso
    If Powershell blocks you from using script it is because it's not signed -> use "Set-ExecutionPolicy -Scope Process Bypass" command beforehand. 

    DOES NOT work as an update launched directly from Windows itself. It needs to be booted form virtual drive
#>
param(
    [Parameter(Mandatory)][string]$SourceIso,
    [Parameter(Mandatory)][string]$TargetIso,
    [string]$WorkDir = 'C:\Win11Lab',
    [string]$Oscdimg = "${env:ProgramFiles(x86)}\Windows Kits\10\Assessment and Deployment Kit\Deployment Tools\amd64\Oscdimg\oscdimg.exe"
)

$ErrorActionPreference = 'Stop'

# --- Pre-checks ---
if (-not (Test-Path -LiteralPath $SourceIso)) { throw "Source ISO not found: $SourceIso" }
if (-not (Test-Path -LiteralPath $Oscdimg))   { throw "oscdimg.exe not found. Install ADK 'Deployment Tools'. Checked: $Oscdimg" }
if (Test-Path -LiteralPath $TargetIso)        { throw "$TargetIso already exists. Delete it or use another -TargetIso." }
if ($WorkDir -match '\s')                     { throw 'WorkDir must not contain spaces.' }

$SourceIso = (Resolve-Path -LiteralPath $SourceIso).Path
$isoDir    = Join-Path $WorkDir 'iso'

# An existing iso folder is reused only if it is a copy of Windows media.
if ((Test-Path -LiteralPath $isoDir) -and -not (Test-Path -LiteralPath (Join-Path $isoDir 'sources\boot.wim'))) {
    throw "$isoDir exists but is not a copy of Windows media. Use another -WorkDir."
}
New-Item -ItemType Directory -Path $isoDir -Force | Out-Null

# --- 1. Copy ISO content (mirror: replaces anything left by an earlier run) ---
Write-Host '1/3 Copying ISO content...'
Mount-DiskImage -ImagePath $SourceIso | Out-Null
try {
    $drive = (Get-DiskImage -ImagePath $SourceIso | Get-Volume).DriveLetter
    if (-not $drive) { throw 'Mounted ISO has no drive letter.' }
    robocopy "${drive}:\" $isoDir /MIR /A-:R /NFL /NDL /NJH /NP
    if ($LASTEXITCODE -ge 8) { throw "robocopy failed, exit code $LASTEXITCODE" }
}
finally {
    Dismount-DiskImage -ImagePath $SourceIso | Out-Null
}

# --- 2. Add autounattend.xml to the root of the media ---
Write-Host '2/3 Adding autounattend.xml...'
$xml = @'
<?xml version="1.0" encoding="utf-8"?>
<unattend xmlns="urn:schemas-microsoft-com:unattend" xmlns:wcm="http://schemas.microsoft.com/WMIConfig/2002/State">
  <settings pass="windowsPE">
    <component name="Microsoft-Windows-Setup" processorArchitecture="amd64" publicKeyToken="31bf3856ad364e35" language="neutral" versionScope="nonSxS">
      <UserData>
        <AcceptEula>true</AcceptEula>
        <ProductKey>
          <Key />
        </ProductKey>
      </UserData>
      <RunSynchronous>
        <RunSynchronousCommand wcm:action="add">
          <Order>1</Order>
          <Path>reg add HKLM\SYSTEM\Setup\LabConfig /v BypassTPMCheck /t REG_DWORD /d 1 /f</Path>
        </RunSynchronousCommand>
        <RunSynchronousCommand wcm:action="add">
          <Order>2</Order>
          <Path>reg add HKLM\SYSTEM\Setup\LabConfig /v BypassSecureBootCheck /t REG_DWORD /d 1 /f</Path>
        </RunSynchronousCommand>
        <RunSynchronousCommand wcm:action="add">
          <Order>3</Order>
          <Path>reg add HKLM\SYSTEM\Setup\LabConfig /v BypassCPUCheck /t REG_DWORD /d 1 /f</Path>
        </RunSynchronousCommand>
        <RunSynchronousCommand wcm:action="add">
          <Order>4</Order>
          <Path>reg add HKLM\SYSTEM\Setup\LabConfig /v BypassRAMCheck /t REG_DWORD /d 1 /f</Path>
        </RunSynchronousCommand>
      </RunSynchronous>
    </component>
  </settings>
</unattend>
'@
[xml]$xml | Out-Null   # stops here if the XML is not well-formed
Set-Content -LiteralPath (Join-Path $isoDir 'autounattend.xml') -Value $xml -Encoding ASCII

# --- 3. Build bootable ISO (BIOS + UEFI) ---
Write-Host '3/3 Building ISO...'
$bootData = "-bootdata:2#p0,e,b$isoDir\boot\etfsboot.com#pEF,e,b$isoDir\efi\microsoft\boot\efisys.bin"
& $Oscdimg -m -o -u2 -udfver102 $bootData $isoDir $TargetIso
if ($LASTEXITCODE -ne 0) { throw "oscdimg failed, exit code $LASTEXITCODE" }

$sizeGB = [math]::Round((Get-Item -LiteralPath $TargetIso).Length / 1GB, 2)
Write-Host "Done: $TargetIso ($sizeGB GB)"
Write-Host "You can now delete the working folder: $WorkDir"
