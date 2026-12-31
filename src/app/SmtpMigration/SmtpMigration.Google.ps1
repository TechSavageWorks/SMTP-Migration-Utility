# =============================================================================
# Google Workspace through Google Cloud Directory Sync (GCDS), added in 1.5.0.
#
# In this mode the app changes Active Directory only (mail and proxyAddresses), and
# GCDS carries the change to Google. Nothing here talks to Google or writes anything:
# it reads a GCDS configuration file (the .xml that Configuration Manager saves) and
# turns what it finds into plain warnings. The file holds encrypted credentials; it is
# read in place and never copied, logged or kept.
#
# GCDS names its settings in the XML differently from version to version, so the
# reader looks for element names by pattern and always says which element it used.
# When it cannot find a setting, the check says so and asks to confirm it in
# Configuration Manager instead of guessing.
# =============================================================================

$script:GcdsMaxBytes = 16MB

function Get-MigXmlLocalName {
    param($Node)
    return [string]$Node.LocalName
}

function Get-MigGcdsValues {
    # Splits an attribute list such as "proxyAddresses, otherMailbox" into names.
    param([string]$Text)
    foreach ($v in @(([string]$Text) -split '[,;\s]+')) {
        $t = $v.Trim()
        if ($t) { $t }
    }
}

function Read-SmtpMigrationGcdsConfig {
    <#
    .SYNOPSIS
        Reads the user settings that matter for an address change from a GCDS
        configuration file. Read-only; DTDs and external entities are refused.
    .OUTPUTS
        EmailAttribute, AliasAttributes, UniqueIdAttribute, GoogleDomain, each with the
        element it came from (EmailElement, AliasElement, UniqueIdElement, DomainElement),
        plus DeletesUsers / SuspendsUsers when the deletion policy could be read.
    #>
    param(
        [Parameter(Mandatory = $true, ParameterSetName = 'Path')][string]$Path,
        [Parameter(Mandatory = $true, ParameterSetName = 'Xml')][AllowEmptyString()][string]$Xml
    )
    if ($PSCmdlet.ParameterSetName -eq 'Path') {
        if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { throw "The GCDS configuration file '$Path' was not found." }
        $info = Get-Item -LiteralPath $Path
        if ($info.Length -gt $script:GcdsMaxBytes) { throw 'This file is too large to be a GCDS configuration file.' }
        $Xml = [System.IO.File]::ReadAllText($info.FullName)
    }
    if ([string]::IsNullOrWhiteSpace($Xml)) { throw 'The GCDS configuration file is empty.' }

    $settings = New-Object System.Xml.XmlReaderSettings
    $settings.DtdProcessing = [System.Xml.DtdProcessing]::Prohibit
    $settings.XmlResolver = $null
    $settings.IgnoreComments = $true
    $doc = New-Object System.Xml.XmlDocument
    $doc.XmlResolver = $null
    $reader = [System.Xml.XmlReader]::Create((New-Object System.IO.StringReader($Xml)), $settings)
    try { $doc.Load($reader) }
    catch { throw "This is not a readable GCDS configuration file: $($_.Exception.Message)" }
    finally { $reader.Close() }

    # The LDAP (Active Directory) side of the configuration, when it can be told apart.
    $ldap = $null
    foreach ($p in @($doc.GetElementsByTagName('plugin'))) {
        $class = [string]$p.GetAttribute('class')
        if ($class -match '(?i)ldap') { $ldap = $p; break }
    }
    $google = $null
    foreach ($p in @($doc.GetElementsByTagName('plugin'))) {
        $class = [string]$p.GetAttribute('class')
        # The LDAP plugin's class name has 'google' in it too (com.google.usersyncapp...).
        if ($class -match '(?i)google' -and $class -notmatch '(?i)ldap') { $google = $p; break }
    }
    $scope = $(if ($ldap) { $ldap } else { $doc.DocumentElement })

    $all = @($scope.SelectNodes('.//*') | Where-Object { $_.NodeType -eq 'Element' })
    $leaf = { param($e) (@($e.ChildNodes | Where-Object { $_.NodeType -eq 'Element' })).Count -eq 0 }

    $first = {
        param([string]$Pattern, [string]$Avoid)
        foreach ($e in $all) {
            $n = Get-MigXmlLocalName $e
            if ($n -notmatch $Pattern) { continue }
            if ($Avoid -and $n -match $Avoid) { continue }
            if (-not (& $leaf $e)) { continue }
            $v = ([string]$e.InnerText).Trim()
            if ($v) { return @{ Name = $n; Value = $v } }
        }
        return $null
    }

    # Primary address: emailAttrName in the versions seen; anything ending in EmailAttr... as a fallback.
    $email = & $first '^(?i)emailAttr(Name)?$' ''
    if (-not $email) { $email = & $first '(?i)^(primary)?(user)?email(address)?attr' '(?i)group|contact|work|alias' }

    # Aliases: any element about aliases that names attributes.
    $aliasNames = New-Object System.Collections.Generic.List[string]
    $aliasElement = ''
    foreach ($e in $all) {
        $n = Get-MigXmlLocalName $e
        if ($n -notmatch '(?i)alias' -or $n -notmatch '(?i)attr') { continue }
        if ($n -match '(?i)group') { continue }
        if (-not (& $leaf $e)) { continue }
        foreach ($v in @(Get-MigGcdsValues ([string]$e.InnerText))) { if (-not ($aliasNames -icontains $v)) { $aliasNames.Add($v) } }
        if (-not $aliasElement) { $aliasElement = $n }
    }

    # Unique identifier: the setting that lets GCDS follow an address change instead of
    # treating the account as new.
    $unique = & $first '(?i)unique.*attr|nonaddresskey.*attr|immutable.*attr|uniqueid' '(?i)group|path|file'

    $domain = $null
    $domainScope = $(if ($google) { $google } else { $doc.DocumentElement })
    foreach ($e in @($domainScope.SelectNodes('.//*') | Where-Object { $_.NodeType -eq 'Element' })) {
        if ((Get-MigXmlLocalName $e) -match '^(?i)(domain|primaryDomain|domainName)$' -and (& $leaf $e)) {
            $v = ([string]$e.InnerText).Trim()
            if ($v -and $v -notmatch '^\$\{') { $domain = @{ Name = (Get-MigXmlLocalName $e); Value = $v }; break }
        }
    }

    return [pscustomobject]@{
        EmailAttribute    = $(if ($email) { [string]$email.Value } else { '' })
        EmailElement      = $(if ($email) { [string]$email.Name } else { '' })
        AliasAttributes   = [string[]]$aliasNames.ToArray()
        AliasElement      = $aliasElement
        UniqueIdAttribute = $(if ($unique) { [string]$unique.Value } else { '' })
        UniqueIdElement   = $(if ($unique) { [string]$unique.Name } else { '' })
        GoogleDomain      = $(if ($domain) { [string]$domain.Value } else { '' })
        DomainElement     = $(if ($domain) { [string]$domain.Name } else { '' })
        FoundLdapPlugin   = [bool]$ldap
    }
}

function New-MigGcdsFinding {
    param([string]$Level, [string]$Key, [string]$Title, [string]$Text)
    return [pscustomobject]@{ Level = $Level; Key = $Key; Title = $Title; Text = $Text }
}

function Get-SmtpMigrationGcdsFindings {
    <#
    .SYNOPSIS
        Pure: turns a GCDS configuration (from Read-SmtpMigrationGcdsConfig, or $null when
        no file was given) into findings for an address change. Level is Ok, Info or
        Warning. A Warning means the change can go wrong in Google as GCDS is set up now.
    #>
    param($Config, [string]$OldDomain, [string]$NewDomain, [string]$DomainSource)
    # The domain is whatever the caller has set (in the window, the New domain field of
    # Step 2); the words say where it came from, so a remembered value is never a surprise.
    $new = $(if ($NewDomain) { $NewDomain } else { 'the new domain' })
    $from = $(if ($DomainSource) { " in $DomainSource" } else { '' })
    $domainText = $(if ($NewDomain) {
        "$NewDomain is the new domain set$from. It must be added and verified in the Google Admin console (Account > Domains) before GCDS runs. Otherwise GCDS cannot give anyone an address on it."
    } else {
        "No new domain is set$from yet. Whatever domain you move to must be added and verified in the Google Admin console (Account > Domains) before GCDS runs. Otherwise GCDS cannot give anyone an address on it."
    })

    if ($null -eq $Config) {
        New-MigGcdsFinding 'Warning' 'NoConfig' 'GCDS settings not checked' 'Choose the GCDS configuration file (the .xml that Configuration Manager saves) to check the settings below. Until then, confirm them by hand in Configuration Manager under User Accounts.'
    }
    else {
        $email = [string]$Config.EmailAttribute
        if (-not $email) {
            New-MigGcdsFinding 'Warning' 'EmailUnknown' 'Email address attribute not found' "The file does not show which Active Directory attribute GCDS reads the email address from. Check User Accounts > Email address attribute in Configuration Manager: it must be mail, because that is what this app changes."
        }
        elseif ($email -ieq 'mail') {
            New-MigGcdsFinding 'Ok' 'Email' 'Email address comes from mail' "GCDS takes each person's Google address from mail ($($Config.EmailElement)), which this app changes. After GCDS runs, the Google account is renamed to the new address."
        }
        else {
            New-MigGcdsFinding 'Warning' 'EmailOther' "Email address comes from $email, not mail" "GCDS takes the Google address from $email ($($Config.EmailElement)), but this app changes mail and proxyAddresses. Google will keep the old address unless $email changes too. Point GCDS at mail, or stop and change $email another way."
        }

        $aliases = @($Config.AliasAttributes)
        if ($aliases.Count -eq 0) {
            New-MigGcdsFinding 'Info' 'AliasNone' 'GCDS does not manage aliases' "No alias attribute is set, so GCDS leaves aliases in Google alone. When GCDS renames an account, Google keeps the old address as an alias by itself, so mail to the old address still arrives."
        }
        elseif ($aliases -icontains 'proxyAddresses') {
            New-MigGcdsFinding 'Ok' 'Alias' 'Aliases come from proxyAddresses' "GCDS reads aliases from $($aliases -join ', ') ($($Config.AliasElement)). This app keeps the old address in proxyAddresses as an alias, so it stays an alias in Google."
        }
        else {
            New-MigGcdsFinding 'Warning' 'AliasOther' "Aliases come from $($aliases -join ', ')" "GCDS makes the aliases in Google match $($aliases -join ', ') ($($Config.AliasElement)), which this app does not change. GCDS could remove the old address that Google keeps as an alias after the rename, and mail to it would bounce. Add proxyAddresses to the alias attributes, or add the old addresses there by hand."
        }

        if ([string]$Config.UniqueIdAttribute) {
            New-MigGcdsFinding 'Ok' 'UniqueId' "Accounts are matched by $($Config.UniqueIdAttribute)" "GCDS follows each account by $($Config.UniqueIdAttribute) ($($Config.UniqueIdElement)), so a new address renames the Google account instead of creating a new one."
        }
        else {
            New-MigGcdsFinding 'Warning' 'UniqueIdMissing' 'No unique identifier attribute found' "Without one, GCDS matches accounts by email address. A new address then looks like a new person: GCDS creates a second Google account and deletes or suspends the old one, with its mail and files. Set User Accounts > Unique identifier attribute to objectGUID in Configuration Manager and run a sync before changing any address. If your version shows it there already, this check could not read it from the file."
        }

        if ([string]$Config.GoogleDomain) {
            New-MigGcdsFinding 'Info' 'Domain' "Google domain in the file: $($Config.GoogleDomain)" $domainText
        }
    }

    if (-not $Config -or -not [string]$Config.GoogleDomain) {
        New-MigGcdsFinding 'Info' 'Domain' "Add $new to Google first" $domainText
    }
    New-MigGcdsFinding 'Info' 'Simulate' 'Simulate before each sync' 'After each batch, run Simulate sync in Configuration Manager. It should list the changed accounts as updates. If it wants to add users and delete or suspend others, stop and fix the unique identifier setting first.'
    New-MigGcdsFinding 'Info' 'PasswordSync' 'Password Sync finds people by mail' 'Google Password Sync looks people up by mail. Run GCDS straight after each batch, so the Google account has the new address before anyone changes a password.'
}
