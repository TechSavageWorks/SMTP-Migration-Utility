#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.0.0' }
<#
    Google Workspace through GCDS (1.5.0): accounts with the address in mail only, the same
    check, confirmation, re-check, verify and undo as every other change, and a read-only
    check of the GCDS configuration file.
#>

BeforeAll {
    $root = Join-Path (Split-Path -Parent $PSScriptRoot) 'src\app'
    Get-Module SmtpMigration | Remove-Module -Force
    Import-Module (Join-Path $root 'SmtpMigration\SmtpMigration.psd1') -Force
    . (Join-Path $root 'Samples\DemoDirectory.ps1')
    function Get-Writes { InModuleScope SmtpMigration { $script:Fake.WriteCount } }
    $script:old = 'old.example.com'
    $script:new = 'new.example.gov'
}

Describe 'The address of an account that never had Exchange' {
    It 'is read from mail only when proxyAddresses has no primary' {
        Get-MigMailOnlyPrimary -Proxies @() -Mail 'a@old.example.com' | Should -Be 'a@old.example.com'
        Get-MigMailOnlyPrimary -Proxies @('smtp:x@old.example.com') -Mail ' a@old.example.com ' | Should -Be 'a@old.example.com'
        Get-MigMailOnlyPrimary -Proxies @('SMTP:b@old.example.com') -Mail 'a@old.example.com' | Should -Be ''
        Get-MigMailOnlyPrimary -Proxies @() -Mail '' | Should -Be ''
        Get-MigMailOnlyPrimary -Proxies @() -Mail 'not an address' | Should -Be ''
        Get-MigMailOnlyPrimary -Proxies @() -Mail 'smtp:a@old.example.com' | Should -Be ''
    }
}

Describe 'Check and apply in Google mode (demo directory)' {
    BeforeEach { Connect-SmtpMigrationDemo -Google | Out-Null }

    It 'still skips a mail-only account for Microsoft 365' {
        $p = Invoke-SmtpMigrationPreflight -Targets @(Import-SmtpMigrationTargets -Identity 'gwhite') -OldDomain $old -NewDomain $new
        $p.Plan[0].Status | Should -Be 'SKIP'
    }

    It 'plans a mail-only account and records where the address came from' {
        $p = Invoke-SmtpMigrationPreflight -MailService Google -Targets @(Import-SmtpMigrationTargets -Identity @('gwhite', 'hlee', 'noaddr')) -OldDomain $old -NewDomain $new
        $p.Settings.MailService | Should -Be 'Google'
        $p.Plan[0].Status | Should -Be 'READY'
        $p.Plan[0].PrimarySource | Should -Be 'mail'
        $p.Plan[0].ProposedMail | Should -Be 'gina.white@new.example.gov'
        $p.Plan[1].Status | Should -Be 'SKIP'
        $p.Plan[1].Reason | Should -Match 'already used'
        $p.Plan[2].Reason | Should -Match 'no email address'
    }

    It 'refuses Exchange Online and hybrid routing' {
        { Invoke-SmtpMigrationPreflight -MailService Google -Directory EXO -Targets @() -OldDomain $old -NewDomain $new } | Should -Throw '*Active Directory only*'
        { Invoke-SmtpMigrationPreflight -MailService Google -Change RoutingAddress -RoutingDomain 'tenant.mail.onmicrosoft.com' -Targets @() } | Should -Throw '*Google Workspace*'
    }

    It 'writes mail and proxyAddresses, keeps the old address as an alias, and undoes exactly' {
        $p = Invoke-SmtpMigrationPreflight -MailService Google -Targets @(Import-SmtpMigrationTargets -Identity 'gwhite') -OldDomain $old -NewDomain $new
        $guid = $p.Plan[0].ObjectGUID
        $folder = Join-Path ([IO.Path]::GetTempPath()) ('google-' + [guid]::NewGuid().ToString('N'))
        try {
            $paths = Save-SmtpMigrationPreflight -Preflight $p -OutputFolder $folder
            { Invoke-SmtpMigrationApply -Preflight $p -Confirmation 'apply' } | Should -Throw
            $r = @(Invoke-SmtpMigrationApply -Preflight $p -Confirmation 'APPLY')
            $r[0].Result | Should -Be 'SUCCESS'
            $o = @(Get-SmtpMigrationFakeObject -ObjectGUID $guid)[0]
            $o.mail | Should -Be 'gina.white@new.example.gov'
            @($o.proxyAddresses) | Should -Contain 'SMTP:gina.white@new.example.gov'
            @($o.proxyAddresses) | Should -Contain 'smtp:gina.white@old.example.com'
            $rr = @(Invoke-SmtpMigrationRollback -RollbackPlan @(Get-SmtpMigrationRollbackPlan -BackupPath $paths.BackupJson) -Confirmation 'ROLLBACK')
            $rr[0].Result | Should -Be 'RESTORED'
            $o = @(Get-SmtpMigrationFakeObject -ObjectGUID $guid)[0]
            $o.mail | Should -Be 'gina.white@old.example.com'
            @($o.proxyAddresses).Count | Should -Be 0
        }
        finally { Remove-Item -LiteralPath $folder -Recurse -Force -ErrorAction SilentlyContinue }
    }

    It 'explains every skip in Google mode in plain words' {
        $p = Invoke-SmtpMigrationPreflight -MailService Google -Targets @(Import-SmtpMigrationTargets -Identity $SmtpMigrationDemoGoogleIdentifiers) -OldDomain $old -NewDomain $new
        foreach ($row in @($p.Plan | Where-Object { $_.Status -eq 'SKIP' })) {
            (Get-SmtpMigrationFixGuidance -Row $row).Key | Should -Not -Be 'Other' -Because "the reason '$($row.Reason)' should have its own guidance"
        }
        (Get-SmtpMigrationFixGuidance -Row @($p.Plan | Where-Object { $_.InputIdentifier -eq 'noaddr' })[0]).Key | Should -Be 'NoAddress'
    }

    It 'writes nothing when the account changed after the check' {
        $p = Invoke-SmtpMigrationPreflight -MailService Google -Targets @(Import-SmtpMigrationTargets -Identity 'gwhite') -OldDomain $old -NewDomain $new
        Set-SmtpMigrationFakeObjectValue -ObjectGUID $p.Plan[0].ObjectGUID -Property proxyAddresses -Value @('SMTP:gina@old.example.com')
        $writes = Get-Writes
        $r = @(Invoke-SmtpMigrationApply -Preflight $p -Confirmation 'APPLY')
        $r[0].Result | Should -Be 'FAILED'
        $r[0].PartialChange | Should -Be 'No'
        Get-Writes | Should -Be $writes
    }
}

Describe 'GCDS configuration check (read-only)' {
    It 'reads the email, alias and unique identifier settings and the Google domain' {
        $xml = '<config><plugin class="com.google.usersyncapp.plugin.ldap.LDAPPlugin"><config><emailAttrName>mail</emailAttrName><aliasEmailAttrNames>proxyAddresses, otherMailbox</aliasEmailAttrNames><uniqueIdAttrName>objectGUID</uniqueIdAttrName></config></plugin><plugin class="com.google.usersyncapp.plugin.google.GooglePlugin"><config><domain>example.com</domain></config></plugin></config>'
        $c = Read-SmtpMigrationGcdsConfig -Xml $xml
        $c.EmailAttribute | Should -Be 'mail'
        $c.AliasAttributes | Should -Be @('proxyAddresses', 'otherMailbox')
        $c.UniqueIdAttribute | Should -Be 'objectGUID'
        $c.GoogleDomain | Should -Be 'example.com'
        @(Get-SmtpMigrationGcdsFindings -Config $c -NewDomain 'new.example.gov' | Where-Object { $_.Level -eq 'Warning' }).Count | Should -Be 0
    }

    It 'warns about each setting that would break an address change' {
        $c = Read-SmtpMigrationGcdsConfig -Xml '<config><plugin class="x.ldap.LDAPPlugin"><config><emailAttrName>userPrincipalName</emailAttrName><aliasEmailAttrNames>otherMailbox</aliasEmailAttrNames></config></plugin></config>'
        $keys = @(Get-SmtpMigrationGcdsFindings -Config $c -NewDomain 'new.example.gov' | Where-Object { $_.Level -eq 'Warning' } | ForEach-Object { $_.Key })
        $keys | Should -Contain 'EmailOther'
        $keys | Should -Contain 'AliasOther'
        $keys | Should -Contain 'UniqueIdMissing'
    }

    It 'asks for the file, and always reminds about the domain, Simulate and Password Sync' {
        $f = @(Get-SmtpMigrationGcdsFindings -Config $null -NewDomain 'new.example.gov')
        @($f | ForEach-Object { $_.Key }) | Should -Be @('NoConfig', 'Domain', 'Simulate', 'PasswordSync')
        $f[1].Title | Should -Match 'new\.example\.gov'
    }

    It 'says where the new domain came from, and names none when none is set' {
        $f = @(Get-SmtpMigrationGcdsFindings -Config $null -NewDomain 'new.example.gov' -DomainSource 'Step 2 (New domain)')
        $f[1].Text | Should -Match 'new\.example\.gov is the new domain set in Step 2'
        $none = @(Get-SmtpMigrationGcdsFindings -Config $null -NewDomain '' -DomainSource 'Step 2 (New domain)')
        $none[1].Title | Should -Be 'Add the new domain to Google first'
        $none[1].Text | Should -Match 'No new domain is set in Step 2'
    }

    It 'refuses a DTD, an empty file and a file that is not XML' {
        { Read-SmtpMigrationGcdsConfig -Xml '<!DOCTYPE x [<!ENTITY e SYSTEM "file:///c:/windows/win.ini">]><config>&e;</config>' } | Should -Throw
        { Read-SmtpMigrationGcdsConfig -Xml '' } | Should -Throw '*empty*'
        { Read-SmtpMigrationGcdsConfig -Xml 'not xml' } | Should -Throw '*not a readable*'
    }

    It 'contains no writes' {
        $text = Get-Content -Raw -LiteralPath (Join-Path (Split-Path -Parent $PSScriptRoot) 'src\app\SmtpMigration\SmtpMigration.Google.ps1')
        $text | Should -Not -Match '(?i)Set-Content|Out-File|WriteAll|Set-Mig|Remove-Item|New-Item'
    }
}
