# ============================================================
#  INVESTIGAR MENSAGENS ESTRANHAS / PERDA DE INTERNET
#  Diagnostica por que recebe mensagens estranhas e perde ligação
# ============================================================

function Titulo {
    param($T)
    Write-Host ""
    Write-Host ("=" * 60) -ForegroundColor Cyan
    Write-Host "  $T" -ForegroundColor Yellow
    Write-Host ("=" * 60) -ForegroundColor Cyan
}

function OK    { param($m) Write-Host "  [OK] $m" -ForegroundColor Green }
function AVISO { param($m) Write-Host "  [!]  $m" -ForegroundColor Yellow }
function ERRO  { param($m) Write-Host "  [X]  $m" -ForegroundColor Red }
function INFO  { param($m) Write-Host "  [i]  $m" -ForegroundColor Cyan }

Clear-Host
Write-Host "╔══════════════════════════════════════════════════════════╗" -ForegroundColor Magenta
Write-Host "║    INVESTIGAÇÃO: MENSAGENS ESTRANHAS / SEM INTERNET      ║" -ForegroundColor Magenta
Write-Host "╚══════════════════════════════════════════════════════════╝" -ForegroundColor Magenta

# ----------------------------------------------------------
Titulo "1. VERIFICAR PROXY (redirecionamento de tráfego)"
# ----------------------------------------------------------
$proxy = Get-ItemProperty -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings" -ErrorAction SilentlyContinue
if ($proxy.ProxyEnable -eq 1) {
    ERRO "PROXY ACTIVO detectado: $($proxy.ProxyServer)"
    ERRO "Isto pode explicar a perda de internet e mensagens estranhas!"
    $resp = Read-Host "  Desactivar proxy? (s/n)"
    if ($resp -eq "s") {
        Set-ItemProperty -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings" -Name ProxyEnable -Value 0
        OK "Proxy desactivado"
    }
} else {
    OK "Sem proxy configurado"
}

# Verificar proxy de sistema
$proxySys = netsh winhttp show proxy 2>$null
Write-Host "  Proxy de sistema:" -ForegroundColor White
$proxySys | ForEach-Object { Write-Host "    $_" -ForegroundColor Gray }

# ----------------------------------------------------------
Titulo "2. VERIFICAR FICHEIRO HOSTS (redirecionamentos DNS locais)"
# ----------------------------------------------------------
$hostsPath = "$env:SystemRoot\System32\drivers\etc\hosts"
$hostsConteudo = Get-Content $hostsPath -ErrorAction SilentlyContinue
$hostsNormais  = @("localhost", "::1 localhost")
$hostsSuspeitos = $hostsConteudo | Where-Object {
    $_ -notmatch "^#" -and $_ -notmatch "^\s*$" -and $_ -notmatch "localhost"
}
if ($hostsSuspeitos.Count -gt 0) {
    AVISO "Entradas suspeitas no ficheiro HOSTS detectadas:"
    $hostsSuspeitos | ForEach-Object { Write-Host "    $_" -ForegroundColor Red }
    Write-Host ""
    AVISO "Estas entradas podem redirecionar sites para endereços falsos!"
    $resp = Read-Host "  Ver ficheiro hosts completo? (s/n)"
    if ($resp -eq "s") {
        Get-Content $hostsPath | ForEach-Object { Write-Host "  $_" -ForegroundColor Gray }
    }
} else {
    OK "Ficheiro HOSTS normal (sem redirecionamentos suspeitos)"
}

# ----------------------------------------------------------
Titulo "3. TESTE DE CONECTIVIDADE INTERNET"
# ----------------------------------------------------------
$testesSites = @(
    @{Host="1.1.1.1"; Nome="Cloudflare DNS"},
    @{Host="8.8.8.8"; Nome="Google DNS"},
    @{Host="google.com"; Nome="Google"},
    @{Host="microsoft.com"; Nome="Microsoft"}
)
foreach ($site in $testesSites) {
    try {
        $ping = Test-Connection -ComputerName $site.Host -Count 2 -Quiet -ErrorAction SilentlyContinue
        if ($ping) {
            OK "$($site.Nome) ($($site.Host)) - Alcançável"
        } else {
            ERRO "$($site.Nome) ($($site.Host)) - NÃO RESPONDE"
        }
    } catch {
        ERRO "$($site.Nome) - Erro: $_"
    }
}

# Verificar resolução DNS
try {
    $dnsTest = Resolve-DnsName "google.com" -ErrorAction Stop | Select-Object -First 1
    OK "DNS resolve google.com -> $($dnsTest.IPAddress)"
} catch {
    ERRO "DNS NÃO ESTÁ A FUNCIONAR: $_"
    AVISO "Verifique se o seu router está a bloquear DNS ou se foi alterado"
}

# ----------------------------------------------------------
Titulo "4. VERIFICAR ADAPTADORES DE REDE VIRTUAIS (VPN/túnel oculto)"
# ----------------------------------------------------------
$adapters = Get-NetAdapter | Where-Object { $_.Status -eq "Up" }
foreach ($adapt in $adapters) {
    $virtual = $adapt.InterfaceDescription -match "Virtual|TAP|VPN|Hamachi|Tunneling|Loopback|WAN Miniport"
    $cor = if ($virtual) { "Yellow" } else { "Cyan" }
    $aviso = if ($virtual) { " <- ADAPTADOR VIRTUAL" } else { "" }
    Write-Host "  $($adapt.Name) - $($adapt.InterfaceDescription)$aviso" -ForegroundColor $cor
}

# ----------------------------------------------------------
Titulo "5. PROCESSOS COM ACESSO À REDE (últimos 5 min)"
# ----------------------------------------------------------
$ligacoes = Get-NetTCPConnection -State Established -ErrorAction SilentlyContinue
$procRede  = $ligacoes | Group-Object OwningProcess | Sort-Object Count -Descending | Select-Object -First 10
Write-Host "  Top processos com mais ligações:" -ForegroundColor White
foreach ($g in $procRede) {
    $proc = Get-Process -Id $g.Name -ErrorAction SilentlyContinue
    $nome = if ($proc) { $proc.Name } else { "PID:$($g.Name)" }
    $cor  = if ($g.Count -gt 10) { "Yellow" } else { "Gray" }
    Write-Host "    $($g.Count)x $nome" -ForegroundColor $cor
}

# ----------------------------------------------------------
Titulo "6. LOGS DE EVENTOS DE REDE (últimas 24h)"
# ----------------------------------------------------------
try {
    $eventos = Get-WinEvent -LogName "Microsoft-Windows-NetworkProfile/Operational" `
        -MaxEvents 20 -ErrorAction SilentlyContinue |
        Select-Object TimeCreated, Id, Message
    Write-Host "  Últimas alterações de rede:" -ForegroundColor White
    foreach ($ev in $eventos | Select-Object -First 10) {
        $msg = $ev.Message -replace "\s+", " "
        if ($msg.Length -gt 80) { $msg = $msg.Substring(0,80) + "..." }
        Write-Host "  $($ev.TimeCreated.ToString('dd/MM HH:mm')) - $msg" -ForegroundColor Gray
    }
} catch {
    AVISO "Não foi possível ler logs de rede (requer Administrador)"
}

# ----------------------------------------------------------
Titulo "7. VERIFICAR SE HÁ SNIFFING NA REDE (modo promíscuo)"
# ----------------------------------------------------------
try {
    $adaptersWmi = Get-WmiObject Win32_NetworkAdapter -ErrorAction SilentlyContinue |
        Where-Object { $_.NetEnabled -eq $true }
    foreach ($adp in $adaptersWmi) {
        # Verificar se está em modo promíscuo (captura todo o tráfego)
        if ($adp.Name -match "WireShark|Npcap|WinPcap") {
            AVISO "Captura de pacotes activa: $($adp.Name) - Alguém pode estar a ver o seu tráfego!"
        }
    }
    $npcap = Get-Service -Name "npcap" -ErrorAction SilentlyContinue
    $winpcap = Get-Service -Name "npf" -ErrorAction SilentlyContinue
    if ($npcap -and $npcap.Status -eq "Running") {
        AVISO "Npcap em execução - software de captura de rede activo"
    }
    if ($winpcap -and $winpcap.Status -eq "Running") {
        AVISO "WinPcap em execução - software de captura de rede activo"
    }
    if (-not $npcap -and -not $winpcap) {
        OK "Nenhum software de captura de rede detectado"
    }
} catch {}

# ----------------------------------------------------------
Titulo "DIAGNÓSTICO CONCLUÍDO"
# ----------------------------------------------------------
Write-Host ""
Write-Host "  SE CONTINUA A TER PROBLEMAS:" -ForegroundColor Yellow
Write-Host "   1. Reinicie o router (desligue 30s)" -ForegroundColor White
Write-Host "   2. Mude a password WiFi (use WPA3 ou WPA2)" -ForegroundColor White
Write-Host "   3. Verifique quem está ligado ao seu WiFi (app do router)" -ForegroundColor White
Write-Host "   4. Execute um antivírus completo (Windows Defender)" -ForegroundColor White
Write-Host "   5. Contacte o seu ISP se o problema persistir" -ForegroundColor White
Write-Host ""
Write-Host "  Prima qualquer tecla para sair..." -ForegroundColor Gray
$null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")
