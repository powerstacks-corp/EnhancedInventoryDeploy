# Offline tests for New-PowerStacksInventoryTables.ps1. The Az and module commands are replaced, so
# nothing signs in to Azure, installs a module, or changes a table.

Describe 'New-PowerStacksInventoryTables.ps1' {
    BeforeAll {
        $script:TablesScript = Join-Path (Split-Path -Parent $PSScriptRoot) 'New-PowerStacksInventoryTables.ps1'
        # Read by the fake Invoke-AzRestMethod below through the caller's scope. A $script: variable
        # there would be the tables script's own.
        $RecordedCalls = New-Object System.Collections.ArrayList

        function Get-PackageProvider { 'NuGet' }
        function Get-Module { 'present' }
        function Import-Module { }
        function Install-Module { throw 'The test must not install a module.' }
        function Connect-AzAccount { throw 'The test must not sign in.' }
        function Get-AzContext { 'context' }
        function Get-AzSubscription { 'subscription' }
        function Set-AzContext { }
        function Invoke-AzRestMethod {
            param($Method, $Path, $Payload)
            [void]$RecordedCalls.Add([pscustomobject]@{
                    Method = $Method
                    Table  = ($Path -replace '^.*/tables/', '' -replace '\?.*$', '')
                    Schema = ($Payload | ConvertFrom-Json).properties.schema
                })
        }

        & $script:TablesScript -SubscriptionId 'sub' -ResourceGroupName 'rg' -WorkspaceName 'law' 6>$null
        $script:Calls = @($RecordedCalls)
    }

    It 'creates the three inventory tables and no others' {
        $script:Calls.Method | Select-Object -Unique | Should -Be 'PUT'
        $script:Calls.Table | Should -Be @(
            'PowerStacksDeviceInventory_CL', 'PowerStacksAppInventory_CL', 'PowerStacksDriverInventory_CL')
    }

    It 'keeps the App Usage columns on the App Inventory table, with RunId_g as a string' {
        $Columns = ($script:Calls | Where-Object { $_.Table -eq 'PowerStacksAppInventory_CL' }).Schema.columns
        ($Columns | Where-Object { $_.name -eq 'RunId_g' }).type | Should -Be 'string'
        foreach ($Name in 'AppUsageEnabled_b', 'WatchingSince_t', 'ExeUsage1_s', 'ExeUsage10_s', 'RowIndex_d', 'RowCount_d') {
            $Columns.name | Should -Contain $Name
        }
    }
}
