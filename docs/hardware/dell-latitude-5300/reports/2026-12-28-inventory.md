<!-- Phase 2 inventory report — generated 2026-12-28T17:01:42+05:30; script hardware/dell-latitude-5300/scripts/inventory.sh; checkout commit 2186858; kernel 7.3.11-arch1-2; machine Dell Inc. Latitude 5300 -->

# Dell Latitude 5300 hardware inventory — 2026-12-28

## Device
Vendor / model:              Dell Inc. / Latitude 5300 (version )
UEFI mode:                   UEFI
Disks:                       sda (28.7G, SanDisk 3.2Gen1) zram0 (4G, disk) nvme0n1 (238.5G, ADATA SX8100NP) 
CPU:                         Intel(R) Core(TM) i5-8265U CPU @ 1.60GHz (8 threads)
RAM:                         15.4 GiB
Microcode:                   0x100 (intel-ucode 20261110-1)

## GPU
GPU:                         VGA compatible controller [0300]: Intel Corporation WhiskeyLake-U GT2 [UHD Graphics 620] [8086:3ea0] (rev 02) [vendor 0x8086 device 0x3ea0] driver i915
Mesa / Vulkan / VA-API:      mesa 1:26.3.3-1;vulkan-intel 1:26.3.3-1;intel-media-driver 26.3.5-1;

## Network and Bluetooth
Wi-Fi chip + driver:         Network controller [0280]: Intel Corporation Cannon Point-LP CNVi [Wireless-AC] [8086:9df0] (rev 30) [vendor 0x8086 device 0x9df0] driver iwlwifi
Wi-Fi firmware:              MISSING (linux-firmware-intel)
Wi-Fi interface:             wlo1
Bluetooth adapter:           hci0 — ?, ?
Bluetooth firmware:          intel/ibt-17-16-1.* installed
USB Bluetooth:               not found

## Input
Touchscreen:                 not detected
Touchpad:                    not detected
Input events:                DELL08B7:00 044E:120A Touchpad [event9 mouse2 ]

## Audio
Audio controller:            Audio device [0403]: Intel Corporation Cannon Point-LP High Definition Audio Controller [8086:9dc8] (rev 30) [vendor 0x8086 device 0x9dc8] driver snd_hda_intel
Audio codec:                 Realtek ALC3254;Intel Kabylake HDMI;
SOF binding:                 snd_sof_pci_intel_cnl loaded

## Power, thermal and backlight
Battery supplies:            AC BAT0 ucsi-source-psy-USBC000:001 
Charge threshold BAT0:       end=80 start=50 (policy: end 80 only, D-64)
Battery health BAT0:         57% (1424000 / 2500000 µAh)
Suspend mode:                [s2idle] deep
Backlight:                   intel_backlight  (max 120000)

## Displays
Output:                      card1-DP-1: disconnected
Output:                      card1-eDP-1: connected
Output:                      card1-HDMI-A-1: disconnected
Output:                      card1-HDMI-A-2: disconnected
eDP-1 modes:                 1920x1080 1920x1080 

## rfkill and hotkeys
rfkill:                      0: hci0: Bluetooth;1: dell-wifi: Wireless LAN;2: dell-bluetooth: Bluetooth;3: phy0: Wireless LAN;
Hotkey devices:              Video Bus [kbd event4 ]
Intel HID events [kbd event5 rfkill ]
Dell WMI hotkeys [kbd event12 rfkill ]
micmute LED:                 platform::micmute
