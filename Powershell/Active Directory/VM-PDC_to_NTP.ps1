#Is your PDC is virtulized and syncs time from Hypervisor? 
#If that's a bingo, here's a quick fix cuz that's no bueno!
#Ofc CMD/POWERSHELL -> right click -> run as admin


w32tm /config /manualpeerlist:"tempus1.gum.gov.pl,0x8 tempus2.gum.gov.pl,0x8 ntp.nask.pl,0x8" /syncfromflags:manual /reliable:yes /update #change time servers to whatever you prefer, those are polish NTP servers btw.
reg add HKLM\SYSTEM\CurrentControlSet\Services\W32Time\TimeProviders\VMICTimeProvider /v Enabled /t REG_DWORD /d 0 /f #basicly we are blocking on registry level time sync call form Hypervisor
net stop w32time && net start w32time 
w32tm /resync /rediscover

#to check for sure:
w32tm /query /status
