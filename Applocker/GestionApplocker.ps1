# Vérification des droits Administrateur
if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Warning "Veuillez lancer ce script en tant qu'Administrateur !"
    Pause
    Exit
}

# Emplacement de la clé de registre de suivi
$RegPath = "HKLM:\SOFTWARE\GestionAppLocker"
$RegName = "Status"

function Set-StatusRegistry {
    param ([int]$Code)
    if (-not (Test-Path $RegPath)) {
        New-Item -Path $RegPath -Force | Out-Null
    }
    Set-ItemProperty -Path $RegPath -Name $RegName -Value $Code -Type DWord
}

# Définition de la stratégie stricte (Liste blanche Program Files/Windows + Appx Windows 11)
$StrictXml = @"
<AppLockerPolicy Version="1">
  <RuleCollection Type="Exe" EnforcementMode="Enabled">
    <FilePathRule Id="fd686d83-a829-4351-8ff4-27c7de5755d2" Name="Admin - Tout autoriser" Description="" UserOrGroupSid="S-1-5-32-544" Action="Allow">
      <Conditions><FilePathCondition Path="*" /></Conditions>
    </FilePathRule>
    <FilePathRule Id="921cc481-6e17-4653-8f75-050b80acca20" Name="Program Files" Description="" UserOrGroupSid="S-1-1-0" Action="Allow">
      <Conditions><FilePathCondition Path="%PROGRAMFILES%\*" /></Conditions>
    </FilePathRule>
    <FilePathRule Id="a61c8b2c-a319-4cd0-9690-d2177cad7b51" Name="Dossier Windows" Description="" UserOrGroupSid="S-1-1-0" Action="Allow">
      <Conditions><FilePathCondition Path="%WINDIR%\*" /></Conditions>
    </FilePathRule>
  </RuleCollection>
  <RuleCollection Type="Msi" EnforcementMode="Enabled">
    <FilePathRule Id="64ad46ff-0d71-4fa0-a30b-3f3d30c5433d" Name="Admin - Tous les MSI" Description="" UserOrGroupSid="S-1-5-32-544" Action="Allow">
      <Conditions><FilePathCondition Path="*" /></Conditions>
    </FilePathRule>
    <FilePathRule Id="5b290184-345a-4453-b184-45305f6d9a54" Name="MSI systeme Windows" Description="" UserOrGroupSid="S-1-1-0" Action="Allow">
      <Conditions><FilePathCondition Path="%WINDIR%\Installer\*" /></Conditions>
    </FilePathRule>
  </RuleCollection>
  <RuleCollection Type="Appx" EnforcementMode="Enabled">
    <FilePublisherRule Id="a9e18c21-ff8f-43cf-b9fc-db40eed693ba" Name="Applications empaquetees signees" Description="" UserOrGroupSid="S-1-1-0" Action="Allow">
      <Conditions>
        <FilePublisherCondition PublisherName="*" ProductName="*" BinaryName="*">
          <BinaryVersionRange LowSection="0.0.0.0" HighSection="*" />
        </FilePublisherCondition>
      </Conditions>
    </FilePublisherRule>
  </RuleCollection>
</AppLockerPolicy>
"@

function Apply-XmlString {
    param ([string]$XmlString)
    $TempFile = "$env:TEMP\applocker_temp_$(Get-Random).xml"
    $XmlString | Out-File -FilePath $TempFile -Encoding UTF8
    Set-AppLockerPolicy -XmlPolicy $TempFile
    Remove-Item -Path $TempFile -Force -ErrorAction SilentlyContinue
}

function Show-Menu {
    Clear-Host
    $Service = Get-Service AppIDSvc -ErrorAction SilentlyContinue
    $Policy = Get-AppLockerPolicy -Local -Xml -ErrorAction SilentlyContinue
    
    $Etat = "INACTIVE (Code 3)"
    $Couleur = "Red"
    if ($Service.Status -eq "Running" -and $Policy -match 'EnforcementMode="Enabled"') {
        $Etat = "ACTIVE (Code 1 - Verrouillage strict)"
        $Couleur = "Green"
    } elseif ($Policy -match 'EnforcementMode="AuditOnly"') {
        $Etat = "EN PAUSE (Code 2 - Mode Audit)"
        $Couleur = "Yellow"
    }

    Write-Host "==========================================" -ForegroundColor Cyan
    Write-Host "   GESTION VERROUILLAGE APPLICATIONS" -ForegroundColor Cyan
    Write-Host "==========================================" -ForegroundColor Cyan
    Write-Host " Etat actuel : " -NoNewline
    Write-Host $Etat -ForegroundColor $Couleur
    Write-Host " Cle Registre: $RegPath\$RegName" -ForegroundColor Gray
    Write-Host "------------------------------------------"
    Write-Host " 1. ACTIVER / INSTALLER la protection (Status = 1)"
    Write-Host " 2. METTRE EN PAUSE (Status = 2)"
    Write-Host " 3. DESACTIVER COMPLETEMENT (Status = 3)"
    Write-Host " 4. Quitter"
    Write-Host "=========================================="
}

do {
    Show-Menu
    $Choix = Read-Host "Votre choix (1-4)"
    switch ($Choix) {
        "1" {
            Set-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Services\AppIDSvc" -Name "Start" -Value 2 -Type DWord
            Apply-XmlString -XmlString $StrictXml
            Start-Service AppIDSvc -ErrorAction SilentlyContinue
            Set-StatusRegistry -Code 1
            Write-Host "`n[OK] Protection activee (Status = 1 enregistre dans le registre)." -ForegroundColor Green
            Pause
        }
        "2" {
            $CurrentPolicy = Get-AppLockerPolicy -Local -Xml -ErrorAction SilentlyContinue
            if ($CurrentPolicy -match 'EnforcementMode="Enabled"') {
                $AuditPolicy = $CurrentPolicy -replace 'EnforcementMode="Enabled"', 'EnforcementMode="AuditOnly"'
                Apply-XmlString -XmlString $AuditPolicy
                Set-StatusRegistry -Code 2
                Write-Host "`n[PAUSE] Protection suspendue (Status = 2 enregistre dans le registre)." -ForegroundColor Yellow
            } else {
                Write-Host "`n[INFO] La protection n'etait pas active." -ForegroundColor Gray
            }
            Pause
        }
        "3" {
            $EmptyXml = '<AppLockerPolicy Version="1"><RuleCollection Type="Exe" EnforcementMode="NotConfigured" /><RuleCollection Type="Msi" EnforcementMode="NotConfigured" /><RuleCollection Type="Appx" EnforcementMode="NotConfigured" /></AppLockerPolicy>'
            Apply-XmlString -XmlString $EmptyXml
            Stop-Service AppIDSvc -Force -ErrorAction SilentlyContinue
            Set-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Services\AppIDSvc" -Name "Start" -Value 3 -Type DWord
            Set-StatusRegistry -Code 3
            Write-Host "`n[SUPPRIME] Protection retiree (Status = 3 enregistre dans le registre)." -ForegroundColor Cyan
            Pause
        }
    }
} while ($Choix -ne "4")
