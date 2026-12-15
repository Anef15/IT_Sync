$XmlContent = @"
<AppLockerPolicy Version="1">
  <!-- 1. EXÉCUTABLES (.exe) : Liste blanche stricte -->
  <RuleCollection Type="Exe" EnforcementMode="Enabled">
    <!-- Autoriser tout pour les Administrateurs -->
    <FilePathRule Id="fd686d83-a829-4351-8ff4-27c7de5755d2" Name="Admin - Tout autoriser" Description="" UserOrGroupSid="S-1-5-32-544" Action="Allow">
      <Conditions>
        <FilePathCondition Path="*" />
      </Conditions>
    </FilePathRule>
    <!-- Autoriser Program Files (64-bit et 32-bit) pour les utilisateurs -->
    <FilePathRule Id="921cc481-6e17-4653-8f75-050b80acca20" Name="Program Files" Description="" UserOrGroupSid="S-1-1-0" Action="Allow">
      <Conditions>
        <FilePathCondition Path="%PROGRAMFILES%\*" />
      </Conditions>
    </FilePathRule>
    <!-- Autoriser le dossier Windows pour les utilisateurs -->
    <FilePathRule Id="a61c8b2c-a319-4cd0-9690-d2177cad7b51" Name="Dossier Windows" Description="" UserOrGroupSid="S-1-1-0" Action="Allow">
      <Conditions>
        <FilePathCondition Path="%WINDIR%\*" />
      </Conditions>
    </FilePathRule>
  </RuleCollection>

  <!-- 2. INSTALLEURS (.msi) : Bloqués pour les utilisateurs -->
  <RuleCollection Type="Msi" EnforcementMode="Enabled">
    <FilePathRule Id="64ad46ff-0d71-4fa0-a30b-3f3d30c5433d" Name="Admin - Tous les MSI" Description="" UserOrGroupSid="S-1-5-32-544" Action="Allow">
      <Conditions>
        <FilePathCondition Path="*" />
      </Conditions>
    </FilePathRule>
    <FilePathRule Id="5b290184-345a-4453-b184-45305f6d9a54" Name="MSI systeme Windows" Description="" UserOrGroupSid="S-1-1-0" Action="Allow">
      <Conditions>
        <FilePathCondition Path="%WINDIR%\Installer\*" />
      </Conditions>
    </FilePathRule>
  </RuleCollection>

  <!-- 3. APPLICATIONS MODERNES WINDOWS 11 (Menu Démarrer, Paramètres, Calculatrice...) -->
  <RuleCollection Type="Appx" EnforcementMode="Enabled">
    <!-- Autoriser toutes les applications signées par Microsoft ou éditeurs de confiance -->
    <FilePublisherRule Id="a9e18c21-ff8f-43cf-b9fc-db40eed693ba" Name="Toutes les applications empaquetees signees" Description="" UserOrGroupSid="S-1-1-0" Action="Allow">
      <Conditions>
        <FilePublisherCondition PublisherName="*" ProductName="*" BinaryName="*">
          <BinaryVersionRange LowSection="0.0.0.0" HighSection="*" />
        </FilePublisherCondition>
      </Conditions>
    </FilePublisherRule>
  </RuleCollection>
</AppLockerPolicy>
"@

$XmlPath = "$env:TEMP\applocker_strict.xml"
$XmlContent | Out-File -FilePath $XmlPath -Encoding UTF8

# S'assurer que le service AppIDSvc démarre automatiquement
Set-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Services\AppIDSvc" -Name "Start" -Value 2 -Type DWord

# Appliquer la stratégie stricte
Set-AppLockerPolicy -XmlPolicy $XmlPath
Remove-Item $XmlPath -Force

Write-Host "Verrouillage total applique ! Redemarrez le PC maintenant." -ForegroundColor Green
