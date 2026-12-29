<#
Listen - we've all been there. You configured your VM before setting up Failover Cluster (or after - you're are on the Santa's naughty list!) and forgot to standarize your VM config & storage location.

And you ended up like this - config here, storage there. Nothing on Cluster Shared Volume so no HA for you!

But don't worry, Maciek got you covered! One simple Powershell command and all will be there!
#>

Move-VMStorage -VMName "<VM name here>" -DestinationStoragePath "C:\ClusterStorage\Volume2\<folder name of your preference>"
