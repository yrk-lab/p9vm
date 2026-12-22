# hyperv.ps1: a Linux VM with nested VT-x under Hyper-V, for the tests
# here, on a Windows 10 or 11 host with an Intel processor.  Run it as
# administrator; README has the rest.  Nothing but the new VM and its
# directory is made.
param(
	[string]$name = 'vmx',
	[string]$dir = "$env:SystemDrive\vm\$name",
	[Parameter(Mandatory)][string]$key,	# ssh public key, the text
	[string]$image,			# a cloud image, qcow2; fetched if not given
	[int64]$mem = 4GB,
	[int]$cpus = 4,
	[int64]$disk = 40GB,
	[string]$switch = 'Default Switch',
	[string]$qemuimg = "$env:ProgramFiles\qemu\qemu-img.exe"
)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$url = 'https://cloud-images.ubuntu.com/releases/noble/release/ubuntu-24.04-server-cloudimg-amd64.img'

if (Get-VM -Name $name -ErrorAction SilentlyContinue) { throw "there is a VM $name" }
if (Test-Path $dir) { throw "there is a $dir" }
if ($key -notmatch '^ssh-') { throw 'key: want the text of a public key' }
New-Item -ItemType Directory $dir | Out-Null

if (-not $image) {
	$image = "$dir\cloud.img"
	Invoke-WebRequest -UseBasicParsing $url -OutFile $image
	$sums = (Invoke-WebRequest -UseBasicParsing ($url -replace '[^/]*$', 'SHA256SUMS')).Content
	if ($sums -is [byte[]]) { $sums = [Text.Encoding]::ASCII.GetString($sums) }
	$sum = (Get-FileHash $image -Algorithm SHA256).Hash.ToLower()
	if ($sums -notmatch "$sum \*?ubuntu-24.04-server-cloudimg-amd64.img") { throw "bad checksum of $image" }
}
& $qemuimg convert -O vhdx -o subformat=dynamic $image "$dir\root.vhdx"
if ($LASTEXITCODE) { throw 'qemu-img failed' }
# Hyper-V refuses a sparse file
fsutil sparse setflag "$dir\root.vhdx" 0 | Out-Null
Resize-VHD "$dir\root.vhdx" -SizeBytes $disk

# cloud-init reads its settings from a volume called CIDATA
New-VHD "$dir\seed.vhdx" -SizeBytes 64MB -Dynamic | Out-Null
# the letter comes last: Explorer offers to format a drive that is not yet
$part = Mount-VHD "$dir\seed.vhdx" -Passthru | Initialize-Disk -PartitionStyle MBR -PassThru |
	New-Partition -UseMaximumSize
$part | Format-Volume -FileSystem FAT32 -NewFileSystemLabel CIDATA -Confirm:$false | Out-Null
$part | Add-PartitionAccessPath -AssignDriveLetter
$letter = ($part | Get-Partition).DriveLetter
$user = @"
#cloud-config
hostname: $name
users:
  - name: vmx
    shell: /bin/bash
    sudo: ALL=(ALL) NOPASSWD:ALL
    groups: [kvm]
    ssh_authorized_keys:
      - $key
package_update: true
packages: [qemu-system-x86, git, gcc, gcc-multilib, make, python3, curl, socat]
write_files:
  - path: /etc/udev/rules.d/99-kvm.rules
    content: |
      KERNEL=="kvm", GROUP="kvm", MODE="0666"
  - path: /etc/sysctl.d/99-userns.conf
    content: |
      kernel.apparmor_restrict_unprivileged_userns=0
runcmd:
  - [sysctl, --system]
  - [modprobe, kvm_intel]
  - [chmod, '666', /dev/kvm]
"@
$utf8 = New-Object Text.UTF8Encoding $false
$d = "${letter}:\"
[IO.File]::WriteAllText("${d}user-data", ($user -replace "`r", '') + "`n", $utf8)
[IO.File]::WriteAllText("${d}meta-data", "instance-id: $name-1`nlocal-hostname: $name`n", $utf8)
Dismount-VHD "$dir\seed.vhdx"

New-VM -Name $name -Generation 2 -Path $dir -VHDPath "$dir\root.vhdx" `
	-MemoryStartupBytes $mem -SwitchName $switch | Out-Null
Add-VMHardDiskDrive -VMName $name -Path "$dir\seed.vhdx"
Set-VMFirmware -VMName $name -EnableSecureBoot Off
# nested VT-x needs memory that does not change size
Set-VMMemory -VMName $name -DynamicMemoryEnabled $false
Set-VMProcessor -VMName $name -Count $cpus -ExposeVirtualizationExtensions $true
# it starts when it is wanted, not with the host
Set-VM -Name $name -AutomaticStartAction Nothing -AutomaticStopAction ShutDown -CheckpointType Disabled
Start-VM -Name $name
"started; in a few minutes: ssh vmx@$name.mshome.net"
