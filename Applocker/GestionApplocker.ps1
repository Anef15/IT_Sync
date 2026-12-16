# Vérification des droits Administrateur
if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Warning "Veuillez lancer ce script en tant qu'Administrateur !"
    Pause
    Exit
}

# Génération des chaînes avec accents via Unicode (indépendant de l'encodage du fichier)
$eAigu = [char]0x00E9
$TxtActive    = "Activ$eAigu"
$TxtSuspendu  = "Suspendu"
$TxtDesactive = "D$eAigu" + "sactiv$eAigu"

# Emplacement de la clé de registre de suivi
$RegPath = "HKLM:\SOFTWARE\GestionAppLocker"
$RegName = "Status"

function Set-StatusRegistry {
    param ([string]$EtatTexte)
    if (-not (Test-Path $RegPath)) {
        New-Item -Path $RegPath -Force | Out-Null
    }
    Set-ItemProperty -Path $RegPath -Name $RegName -Value $EtatTexte -Type String
}

# Définition de la stratégie stricte (avec exception BGInfo et blocage Store/MSIX/Winget)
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
    <FilePathRule Id="b8a9e2c1-4f7a-4b1e-9d3c-8f6a2e1c5d90" Name="Autoriser BGInfo" Description="Exception pour BGInfo" UserOrGroupSid="S-1-1-0" Action="Allow">
      <Conditions><FilePathCondition Path="C:\IT\Sync\BGInfo\*" /></Conditions>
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
    <FilePublisherRule Id="a1b2c3d4-0001-4000-8000-000000000001" Name="Admin - Toutes les applications empaquetees" Description="Exemption Administrateurs" UserOrGroupSid="S-1-5-32-544" Action="Allow">
      <Conditions>
        <FilePublisherCondition PublisherName="*" ProductName="*" BinaryName="*">
          <BinaryVersionRange LowSection="0.0.0.0" HighSection="*" />
        </FilePublisherCondition>
      </Conditions>
    </FilePublisherRule>
    <FilePublisherRule Id="a1b2c3d4-0002-4000-8000-000000000002" Name="Autoriser composants systeme Microsoft" Description="Autorise les apps natives Windows (Parametres, Calculatrice, etc.)" UserOrGroupSid="S-1-1-0" Action="Allow">
      <Conditions>
        <FilePublisherCondition PublisherName="CN=Microsoft Windows, O=Microsoft Corporation, L=Redmond, S=Washington, C=US" ProductName="*" BinaryName="*">
          <BinaryVersionRange LowSection="0.0.0.0" HighSection="*" />
        </FilePublisherCondition>
      </Conditions>
    </FilePublisherRule>
    <FilePublisherRule Id="a1b2c3d4-0003-4000-8000-000000000003" Name="Autoriser apps signe Microsoft Corporation" Description="Autorise les apps officielles Microsoft (Terminal, Notepad, etc.)" UserOrGroupSid="S-1-1-0" Action="Allow">
      <Conditions>
        <FilePublisherCondition PublisherName="CN=Microsoft Corporation, O=Microsoft Corporation, L=Redmond, S=Washington, C=US" ProductName="*" BinaryName="*">
          <BinaryVersionRange LowSection="0.0.0.0" HighSection="*" />
        </FilePublisherCondition>
      </Conditions>
    </FilePublisherRule>
    <FilePublisherRule Id="a1b2c3d4-0004-4000-8000-000000000004" Name="Bloquer Microsoft Store" Description="Interdit le Store aux non-admins" UserOrGroupSid="S-1-1-0" Action="Deny">
      <Conditions>
        <FilePublisherCondition PublisherName="*" ProductName="Microsoft.WindowsStore" BinaryName="*">
          <BinaryVersionRange LowSection="0.0.0.0" HighSection="*" />
        </FilePublisherCondition>
      </Conditions>
    </FilePublisherRule>
    <FilePublisherRule Id="a1b2c3d4-0005-4000-8000-000000000005" Name="Bloquer Winget et installateur MSIX" Description="Interdit winget et le double-clic sur les fichiers .msix/.appx" UserOrGroupSid="S-1-1-0" Action="Deny">
      <Conditions>
        <FilePublisherCondition PublisherName="*" ProductName="Microsoft.DesktopAppInstaller" BinaryName="*">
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
    
    $Etat = $TxtDesactive
    $Couleur = "Red"
    if ($Service.Status -eq "Running" -and $Policy -match 'EnforcementMode="Enabled"') {
        $Etat = "$TxtActive (Verrouillage strict)"
        $Couleur = "Green"
    } elseif ($Policy -match 'EnforcementMode="AuditOnly"') {
        $Etat = "$TxtSuspendu (Mode Audit)"
        $Couleur = "Yellow"
    }

    Write-Host "==========================================" -ForegroundColor Cyan
    Write-Host "   GESTION VERROUILLAGE APPLICATIONS" -ForegroundColor Cyan
    Write-Host "==========================================" -ForegroundColor Cyan
    Write-Host " Etat actuel : " -NoNewline
    Write-Host $Etat -ForegroundColor $Couleur
    Write-Host " Cle Registre: $RegPath\$RegName" -ForegroundColor Gray
    Write-Host "------------------------------------------"
    Write-Host " 1. ACTIVER / INSTALLER la protection"
    Write-Host " 2. SUSPENDRE (Mettre en pause)"
    Write-Host " 3. DESACTIVER COMPLETEMENT (Supprimer)"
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
            Set-StatusRegistry -EtatTexte $TxtActive
            Write-Host "`n[OK] Protection activee (Status = '$TxtActive')." -ForegroundColor Green
            Pause
        }
        "2" {
            $CurrentPolicy = Get-AppLockerPolicy -Local -Xml -ErrorAction SilentlyContinue
            if ($CurrentPolicy -match 'EnforcementMode="Enabled"') {
                $AuditPolicy = $CurrentPolicy -replace 'EnforcementMode="Enabled"', 'EnforcementMode="AuditOnly"'
                Apply-XmlString -XmlString $AuditPolicy
                Set-StatusRegistry -EtatTexte $TxtSuspendu
                Write-Host "`n[PAUSE] Protection suspendue (Status = '$TxtSuspendu')." -ForegroundColor Yellow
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
            Set-StatusRegistry -EtatTexte $TxtDesactive
            Write-Host "`n[SUPPRIME] Protection retiree (Status = '$TxtDesactive')." -ForegroundColor Cyan
            Pause
        }
    }
} while ($Choix -ne "4")
