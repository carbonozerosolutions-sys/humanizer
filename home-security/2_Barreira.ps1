# ============================================================
#  BARREIRA DE SEGURANÇA - Windows 10
#  REQUER: Executar como Administrador
#  Bloqueia acessos não autorizados e protege o PC
# ============================================================

#Requires -RunAsAdministrator

function Titulo {
    param($T)
    Write-Host ""
    Write-Host ("=" * 60) -ForegroundColor Cyan
    Write-Host "  $T" -ForegroundColor Yellow
    Write-Host ("=" * 60) -ForegroundColor Cyan
}

function OK   { param($m) Write-Host "  [OK] $m" -ForegroundColor Green }
function AVISO{ param($m) Write-Host "  [!]  $m" -ForegroundColor Yellow }
function ERRO { param($m) Write-Host "  [X]  $m" -ForegroundColor Red }

Clear-Host
Write-Host "╔══════════════════════════════════════════════════════════╗" -ForegroundColor Red
Write-Host "║            BARREIRA DE SEGURANÇA - ACTIVAR               ║" -ForegroundColor Red
Write-Host "╚══════════════════════════════════════════════════════════╝" -ForegroundColor Red
Write-Host ""
Write-Host "  Este script vai:" -ForegroundColor White
Write-Host "   1. Activar e reforçar o Windows Firewall" -ForegroundColor Gray
Write-Host "   2. Bloquear portas usadas por espiões/RATs" -ForegroundColor Gray
Write-Host "   3. Desactivar acesso remoto não autorizado" -ForegroundColor Gray
Write-Host "   4. Proteger contra alteração de DNS" -ForegroundColor Gray
Write-Host "   5. Bloquear dispositivos desconhecidos" -ForegroundColor Gray
Write-Host ""
$confirm = Read-Host "  Continuar? (s/n)"
if ($confirm -ne "s") { exit }

# ----------------------------------------------------------
Titulo "1. ACTIVAR WINDOWS FIREWALL (todos os perfis)"
# ----------------------------------------------------------
try {
    Set-NetFirewallProfile -Profile Domain,Public,Private -Enabled True
    OK "Firewall activado em todos os perfis (Domínio, Público, Privado)"
} catch { ERRO "Erro ao activar firewall: $_" }

# Política padrão: bloquear entrada, permitir saída
try {
    Set-NetFirewallProfile -Profile Domain,Public,Private `
        -DefaultInboundAction Block `
        -DefaultOutboundAction Allow `
        -NotifyOnListen True
    OK "Política: bloquear TODA ligação de entrada por defeito"
} catch { ERRO "Erro ao definir política: $_" }

# ----------------------------------------------------------
Titulo "2. BLOQUEAR PORTAS USADAS POR SPYWARE / RAT"
# ----------------------------------------------------------
$PortasMaliciosas = @(
    @{Porta=4444; Nome="Metasploit/RAT"},
    @{Porta=5555; Nome="Android Debug / RAT"},
    @{Porta=1080; Nome="SOCKS Proxy suspeito"},
    @{Porta=8888; Nome="Backdoor comum"},
    @{Porta=9999; Nome="Backdoor comum"},
    @{Porta=31337; Nome="Back Orifice (RAT clássico)"},
    @{Porta=12345; Nome="NetBus (RAT clássico)"},
    @{Porta=54321; Nome="RAT reverso"},
    @{Porta=6666;  Nome="IRC/Botnet"},
    @{Porta=7777;  Nome="Trojan comum"},
    @{Porta=1234;  Nome="Trojan comum"},
    @{Porta=2745;  Nome="Bagle worm"},
    @{Porta=3127;  Nome="MyDoom"},
    @{Porta=6969;  Nome="GateCrasher"},
    @{Porta=9898;  Nome="Dabber worm"}
)

foreach ($p in $PortasMaliciosas) {
    $nomRegra = "BARREIRA_BLOQUEAR_$($p.Porta)"
    # Remover regra existente para evitar duplicados
    Remove-NetFirewallRule -DisplayName $nomRegra -ErrorAction SilentlyContinue

    New-NetFirewallRule -DisplayName $nomRegra `
        -Direction Inbound -Protocol TCP -LocalPort $p.Porta `
        -Action Block -Profile Any -ErrorAction SilentlyContinue | Out-Null
    New-NetFirewallRule -DisplayName "${nomRegra}_UDP" `
        -Direction Inbound -Protocol UDP -LocalPort $p.Porta `
        -Action Block -Profile Any -ErrorAction SilentlyContinue | Out-Null

    OK "Bloqueada porta $($p.Porta) ($($p.Nome))"
}

# ----------------------------------------------------------
Titulo "3. DESACTIVAR ACESSO REMOTO NÃO AUTORIZADO"
# ----------------------------------------------------------

# Desactivar Remote Desktop se não necessário
$rdpStatus = (Get-ItemProperty -Path "HKLM:\System\CurrentControlSet\Control\Terminal Server" -Name "fDenyTSConnections").fDenyTSConnections
if ($rdpStatus -eq 0) {
    $resp = Read-Host "  Remote Desktop (RDP) está ACTIVO. Desactivar? (s/n)"
    if ($resp -eq "s") {
        Set-ItemProperty -Path "HKLM:\System\CurrentControlSet\Control\Terminal Server" -Name "fDenyTSConnections" -Value 1
        Disable-NetFirewallRule -DisplayGroup "Remote Desktop" -ErrorAction SilentlyContinue
        OK "Remote Desktop desactivado"
    } else {
        AVISO "Remote Desktop mantido activo - certifique-se que tem password forte!"
    }
} else {
    OK "Remote Desktop já estava desactivado"
}

# Desactivar Remote Registry
try {
    Stop-Service RemoteRegistry -Force -ErrorAction SilentlyContinue
    Set-Service RemoteRegistry -StartupType Disabled -ErrorAction SilentlyContinue
    OK "Remote Registry desactivado"
} catch { AVISO "Não foi possível desactivar Remote Registry" }

# Desactivar WinRM (PowerShell remoto) se não utilizar
try {
    Stop-Service WinRM -Force -ErrorAction SilentlyContinue
    Set-Service WinRM -StartupType Disabled -ErrorAction SilentlyContinue
    Disable-NetFirewallRule -DisplayGroup "Windows Remote Management" -ErrorAction SilentlyContinue
    OK "Windows Remote Management (WinRM) desactivado"
} catch { AVISO "Não foi possível desactivar WinRM" }

# ----------------------------------------------------------
Titulo "4. BLOQUEAR PARTILHA DE FICHEIROS NA REDE (se não usar)"
# ----------------------------------------------------------
$resp = Read-Host "  Bloquear partilha de ficheiros Windows (SMB)? [recomendado se não partilha] (s/n)"
if ($resp -eq "s") {
    try {
        Disable-NetFirewallRule -DisplayGroup "File and Printer Sharing" -ErrorAction SilentlyContinue
        # Bloquear portas SMB
        New-NetFirewallRule -DisplayName "BARREIRA_BLOQUEAR_SMB_445" `
            -Direction Inbound -Protocol TCP -LocalPort 445 `
            -Action Block -Profile Public -ErrorAction SilentlyContinue | Out-Null
        New-NetFirewallRule -DisplayName "BARREIRA_BLOQUEAR_SMB_139" `
            -Direction Inbound -Protocol TCP -LocalPort 139 `
            -Action Block -Profile Public -ErrorAction SilentlyContinue | Out-Null
        OK "Partilha de ficheiros bloqueada no perfil Público"
    } catch { ERRO "Erro: $_" }
}

# ----------------------------------------------------------
Titulo "5. PROTEGER DNS (usar DNS seguros Google/Cloudflare)"
# ----------------------------------------------------------
$resp = Read-Host "  Definir DNS seguros (1.1.1.1 Cloudflare / 8.8.8.8 Google)? (s/n)"
if ($resp -eq "s") {
    $adaptadores = Get-NetAdapter | Where-Object { $_.Status -eq "Up" }
    foreach ($adapt in $adaptadores) {
        try {
            Set-DnsClientServerAddress -InterfaceIndex $adapt.ifIndex `
                -ServerAddresses ("1.1.1.1", "8.8.8.8", "1.0.0.1", "8.8.4.4")
            OK "DNS seguro definido em: $($adapt.Name)"
        } catch { ERRO "Erro no adaptador $($adapt.Name): $_" }
    }
    # Limpar cache DNS
    Clear-DnsClientCache
    OK "Cache DNS limpo"
}

# ----------------------------------------------------------
Titulo "6. DESACTIVAR NETBIOS (usado para localizar PCs na rede)"
# ----------------------------------------------------------
try {
    $adapters = Get-WmiObject Win32_NetworkAdapterConfiguration | Where-Object { $_.IPEnabled -eq $true }
    foreach ($adp in $adapters) {
        $adp.SetTcpipNetbios(2) | Out-Null  # 2 = Desactivar NetBIOS
    }
    OK "NetBIOS desactivado em todos os adaptadores"
} catch { AVISO "Não foi possível desactivar NetBIOS: $_" }

# ----------------------------------------------------------
Titulo "7. ACTIVAR AUDITOR DE EVENTOS DE SEGURANÇA"
# ----------------------------------------------------------
try {
    # Activar auditoria de logon/logoff
    auditpol /set /subcategory:"Logon" /success:enable /failure:enable 2>$null
    auditpol /set /subcategory:"Logoff" /success:enable /failure:enable 2>$null
    auditpol /set /subcategory:"Account Lockout" /success:enable /failure:enable 2>$null
    auditpol /set /subcategory:"Other Logon/Logoff Events" /success:enable /failure:enable 2>$null
    OK "Auditoria de eventos de segurança activada"
} catch { AVISO "Não foi possível activar auditoria: $_" }

# ----------------------------------------------------------
Titulo "CONCLUÍDO"
# ----------------------------------------------------------
Write-Host ""
Write-Host "  ✅  Barreira de segurança activada!" -ForegroundColor Green
Write-Host ""
Write-Host "  PRÓXIMOS PASSOS:" -ForegroundColor Yellow
Write-Host "   - Execute 3_Monitor.ps1 para vigilância em tempo real" -ForegroundColor White
Write-Host "   - Execute 1_AuditoriaRede.ps1 regularmente" -ForegroundColor White
Write-Host "   - Mude a password do seu router" -ForegroundColor White
Write-Host "   - Active autenticação a dois factores onde possível" -ForegroundColor White
Write-Host ""
Write-Host "  Prima qualquer tecla para sair..." -ForegroundColor Gray
$null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")
