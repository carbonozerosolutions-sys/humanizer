# ============================================================
#  AUDITORIA DE REDE DOMÉSTICA - Windows 10
#  Executa como Administrador: clique direito > "Run as Administrator"
# ============================================================

param([switch]$SalvarRelatorio)

$DataHora = Get-Date -Format "yyyy-MM-dd_HH-mm"
$Relatorio = [System.Collections.Generic.List[string]]::new()

function Escrever {
    param($Texto, $Cor = "White")
    Write-Host $Texto -ForegroundColor $Cor
    $script:Relatorio.Add($Texto)
}

function Titulo {
    param($T)
    Escrever ""
    Escrever ("=" * 60) "Cyan"
    Escrever "  $T" "Yellow"
    Escrever ("=" * 60) "Cyan"
}

Clear-Host
Escrever "╔══════════════════════════════════════════════════════════╗" "Green"
Escrever "║        AUDITORIA DE SEGURANÇA DA REDE DOMÉSTICA          ║" "Green"
Escrever "║                  $DataHora                   ║" "Green"
Escrever "╚══════════════════════════════════════════════════════════╝" "Green"

# ----------------------------------------------------------
Titulo "1. ENDEREÇOS IP E INTERFACES DE REDE"
# ----------------------------------------------------------
$Interfaces = Get-NetIPAddress -AddressFamily IPv4 | Where-Object { $_.InterfaceAlias -notlike "*Loopback*" }
foreach ($if in $Interfaces) {
    Escrever "  Interface : $($if.InterfaceAlias)" "White"
    Escrever "  IP Local  : $($if.IPAddress)" "Cyan"
    Escrever "  Prefixo   : $($if.PrefixLength)" "Gray"
    Escrever ""
}

# ----------------------------------------------------------
Titulo "2. GATEWAY E DNS (verifica se foram alterados)"
# ----------------------------------------------------------
$Gateways = Get-NetRoute -DestinationPrefix "0.0.0.0/0" | Select-Object -ExpandProperty NextHop
Escrever "  Gateways detectados:" "White"
foreach ($gw in $Gateways) { Escrever "    -> $gw" "Cyan" }

$DNS = Get-DnsClientServerAddress -AddressFamily IPv4 | Where-Object { $_.ServerAddresses.Count -gt 0 }
Escrever ""
Escrever "  Servidores DNS configurados:" "White"
foreach ($d in $DNS) {
    Escrever "    Interface: $($d.InterfaceAlias)" "Gray"
    foreach ($s in $d.ServerAddresses) {
        $alerta = ""
        # DNS suspeitos conhecidos que redirecionam tráfego
        $dnsSuspeitos = @("85.255.", "194.165.", "91.108.", "45.33.")
        foreach ($sus in $dnsSuspeitos) {
            if ($s.StartsWith($sus)) { $alerta = " ⚠️  DNS SUSPEITO!" }
        }
        Escrever "      $s$alerta" $(if ($alerta) { "Red" } else { "Cyan" })
    }
}

# ----------------------------------------------------------
Titulo "3. LIGAÇÕES DE REDE ATIVAS (conexões abertas)"
# ----------------------------------------------------------
$Ligacoes = Get-NetTCPConnection | Where-Object { $_.State -eq "Established" } |
    Select-Object LocalAddress, LocalPort, RemoteAddress, RemotePort, OwningProcess, State

$ProcessosSuspeitos = @()
foreach ($lig in $Ligacoes) {
    try {
        $proc = Get-Process -Id $lig.OwningProcess -ErrorAction SilentlyContinue
        $nomeProc = if ($proc) { $proc.Name } else { "Desconhecido" }

        # IPs privados (normais na rede local)
        $ipPrivado = $lig.RemoteAddress -match "^(10\.|172\.(1[6-9]|2[0-9]|3[01])\.|192\.168\.|127\.)"
        $cor = if ($ipPrivado) { "Gray" } else { "Yellow" }

        Escrever "  $nomeProc (PID:$($lig.OwningProcess)) -> $($lig.RemoteAddress):$($lig.RemotePort)" $cor

        # Portas suspeitas comuns de RAT/spyware
        $portasSuspeitas = @(4444, 5555, 1080, 8888, 9999, 31337, 12345, 54321, 6666, 7777)
        if ($lig.RemotePort -in $portasSuspeitas -or $lig.LocalPort -in $portasSuspeitas) {
            Escrever "    ⚠️  PORTA SUSPEITA DETECTADA! ($($lig.RemotePort))" "Red"
            $ProcessosSuspeitos += "$nomeProc -> $($lig.RemoteAddress):$($lig.RemotePort)"
        }
    } catch {}
}

# ----------------------------------------------------------
Titulo "4. PROGRAMAS A INICIAR COM O WINDOWS (startup)"
# ----------------------------------------------------------
$StartupKeys = @(
    "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run",
    "HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run",
    "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run"
)
foreach ($key in $StartupKeys) {
    if (Test-Path $key) {
        $items = Get-ItemProperty -Path $key -ErrorAction SilentlyContinue
        $items.PSObject.Properties | Where-Object { $_.Name -notlike "PS*" } | ForEach-Object {
            Escrever "  [$key]" "Gray"
            Escrever "    Nome  : $($_.Name)" "White"
            Escrever "    Caminho: $($_.Value)" "Cyan"
        }
    }
}

# ----------------------------------------------------------
Titulo "5. SERVIÇOS DO WINDOWS EM EXECUÇÃO (filtra desconhecidos)"
# ----------------------------------------------------------
$Servicos = Get-Service | Where-Object { $_.Status -eq "Running" -and $_.StartType -ne "Disabled" }
$ServicosNaoMicrosoft = $Servicos | Where-Object {
    $svc = $_
    try {
        $wmi = Get-WmiObject Win32_Service -Filter "Name='$($svc.Name)'" -ErrorAction SilentlyContinue
        $wmi -and $wmi.PathName -and $wmi.PathName -notmatch "system32|SysWOW64|Microsoft|Windows"
    } catch { $false }
}
foreach ($s in $ServicosNaoMicrosoft) {
    Escrever "  $($s.Name) - $($s.DisplayName)" "Yellow"
}
if ($ServicosNaoMicrosoft.Count -eq 0) { Escrever "  Nenhum serviço suspeito encontrado." "Green" }

# ----------------------------------------------------------
Titulo "6. TABELA ARP (dispositivos na sua rede local)"
# ----------------------------------------------------------
Escrever "  Dispositivos detectados na rede:" "White"
$arp = arp -a 2>$null
$arp | Where-Object { $_ -match "(\d+\.\d+\.\d+\.\d+)" -and $_ -notmatch "224\.|239\.|255\." } |
    ForEach-Object { Escrever "  $_" "Cyan" }

# ----------------------------------------------------------
Titulo "7. RESUMO DE ALERTAS"
# ----------------------------------------------------------
if ($ProcessosSuspeitos.Count -gt 0) {
    Escrever "  ⚠️  ATENÇÃO - Ligações suspeitas encontradas:" "Red"
    $ProcessosSuspeitos | ForEach-Object { Escrever "    - $_" "Red" }
    Escrever ""
    Escrever "  RECOMENDAÇÃO: Execute o script 2_Barreira.ps1 imediatamente!" "Yellow"
} else {
    Escrever "  Nenhuma ligação suspeita óbvia detectada." "Green"
    Escrever "  Execute regularmente para monitorizar mudanças." "White"
}

Escrever ""

# Guardar relatório
if ($SalvarRelatorio -or ((Read-Host "  Guardar relatório em ficheiro? (s/n)") -eq "s")) {
    $caminho = "$env:USERPROFILE\Desktop\Auditoria_$DataHora.txt"
    $Relatorio | Out-File -FilePath $caminho -Encoding UTF8
    Escrever "  Relatório guardado em: $caminho" "Green"
}

Escrever ""
Escrever "  Prima qualquer tecla para sair..." "Gray"
$null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")
