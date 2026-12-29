# Import the Active Directory module
Import-Module ActiveDirectory

# Get all AD users and count them
$userCount = (Get-ADUser -Filter *).Count

# Display the count
Write-Output "Total number of Active Directory users: $userCount"
