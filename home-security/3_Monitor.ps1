# ============================================================
#  MONITOR DE SEGURANÇA EM TEMPO REAL - Windows 10
#  Vigia a rede e alerta para atividade suspeita
#  Prima Ctrl+C para parar
# ============================================================

param(
    [int]$IntervaloSegundos = 10,
    [switch]$SomAlertas,
    [string]$LogFicheiro = "$env:USERPROFILE\Desktop\Monitor_Seguranca.log"
)

$EstadoAnterior = @{}
$AlertasEnviados = @{}

function Log {
    param($Msg, $Nivel = "INFO", $Cor = "White")
    $ts = Get-Date -Format "HH:mm:ss"
    $linha = "[$ts][$Nivel] $Msg"
    Write-Host $linha -ForegroundColor $Cor
    Add-Content -Path $LogFicheiro -Value $linha -ErrorAction SilentlyContinue
}

function Alerta {
    param($Msg)
    Log "⚠️  ALERTA: $Msg" "ALERTA" "Red"
    if ($SomAlertas) {
        [console]::beep(1000, 300)
        [console]::beep(800, 300)
        [console]::beep(1000, 300)
    }
    # Notificação Windows
    try {
        Add-Type -AssemblyName System.Windows.Forms -ErrorAction SilentlyContinue
        $notify = New-Object System.Windows.Forms.NotifyIcon
        $notify.Icon = [System.Drawing.SystemIcons]::Warning
        $notify.BalloonTipIcon = "Warning"
        $notify.BalloonTipTitle = "Monitor Seguranca"
        $notify.BalloonTipText = $Msg
        $notify.Visible = $true
        $notify.ShowBalloonTip(5000)
    } catch {}
}

function Obter-LigacoesActuais {
    Get-NetTCPConnection -ErrorAction SilentlyContinue |
        Where-Object { $_.State -eq "Established" } |
        Select-Object `
            @{N="Chave"; E={"$($_.LocalAddress):$($_.LocalPort)->$($_.RemoteAddress):$($_.RemotePort)"}},
            LocalAddress, LocalPort, RemoteAddress, RemotePort, OwningProcess
}

function Verificar-DNS {
    $dns = Get-DnsClientServerAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
        Where-Object { $_.ServerAddresses.Count -gt 0 }
    $dnsSeguros = @("1.1.1.1","8.8.8.8","1.0.0.1","8.8.4.4","9.9.9.9","208.67.222.222")
    foreach ($d in $dns) {
        foreach ($s in $d.ServerAddresses) {
            if ($s -notin $dnsSeguros -and $s -notmatch "^(192\.168\.|10\.|172\.(1[6-9]|2[0-9]|3[01])\.)" ) {
                Alerta "DNS SUSPEITO detectado: $s em $($d.InterfaceAlias)"
            }
        }
    }
}

function Verificar-NovosDispositivos {
    $arp = arp -a 2>$null | Where-Object { $_ -match "(\d+\.\d+\.\d+\.\d+)\s+([\w-]+)" }
    foreach ($linha in $arp) {
        if ($linha -match "(\d+\.\d+\.\d+\.\d+)\s+([\w-]+)") {
            $ip  = $Matches[1]
            $mac = $Matches[2]
            $chave = "$ip|$mac"
            if (-not $script:DispositivosConhecidos.Contains($chave) -and $ip -notmatch "224\.|239\.|255\.") {
                Alerta "NOVO DISPOSITIVO na rede: IP=$ip  MAC=$mac"
                $script:DispositivosConhecidos.Add($chave) | Out-Null
            }
        }
    }
}

function Verificar-ProcessosSuspeitos {
    $portasMal = @(4444,5555,1080,8888,9999,31337,12345,54321,6666,7777,1234,2745,3127,6969,9898)
    $ligacoes  = Obter-LigacoesActuais
    foreach ($lig in $ligacoes) {
        $chave = $lig.Chave
        if ($chave -notin $EstadoAnterior.Keys) {
            # Nova ligação
            $proc = Get-Process -Id $lig.OwningProcess -ErrorAction SilentlyContinue
            $nomeProc = if ($proc) { $proc.Name } else { "PID:$($lig.OwningProcess)" }

            if ($lig.RemotePort -in $portasMal -or $lig.LocalPort -in $portasMal) {
                Alerta "PORTA SUSPEITA: $nomeProc -> $($lig.RemoteAddress):$($lig.RemotePort)"
            }

            # IP externo novo
            if ($lig.RemoteAddress -notmatch "^(10\.|172\.(1[6-9]|2[0-9]|3[01])\.|192\.168\.|127\.|::1|0\.0\.0\.0)") {
                Log "Nova ligação externa: $nomeProc -> $($lig.RemoteAddress):$($lig.RemotePort)" "REDE" "Cyan"
            }
        }
    }

    # Detectar ligações encerradas
    foreach ($chave in $EstadoAnterior.Keys) {
        $ligActual = $ligacoes | Where-Object { $_.Chave -eq $chave }
        if (-not $ligActual) {
            Log "Ligação encerrada: $chave" "REDE" "Gray"
        }
    }

    # Actualizar estado
    $script:EstadoAnterior = @{}
    foreach ($lig in $ligacoes) { $script:EstadoAnterior[$lig.Chave] = $lig }
}

function Verificar-LoopbackSuspeito {
    # Detectar processos a ouvir em todas as interfaces (0.0.0.0) sem ser serviços legítimos
    $escutando = Get-NetTCPConnection -State Listen -ErrorAction SilentlyContinue |
        Where-Object { $_.LocalAddress -eq "0.0.0.0" }
    $portasLegitimas = @(80,443,135,445,139,1900,5040,7680,49152..65535)
    foreach ($esc in $escutando) {
        if ($esc.LocalPort -notin $portasLegitimas -and $esc.LocalPort -lt 10000) {
            $proc = Get-Process -Id $esc.OwningProcess -ErrorAction SilentlyContinue
            $nome = if ($proc) { $proc.Name } else { "PID:$($esc.OwningProcess)" }
            $chaveAlerta = "listen_$($esc.LocalPort)"
            if ($chaveAlerta -notin $script:AlertasEnviados.Keys) {
                Alerta "PROCESSO A ESCUTAR em todas as interfaces: $nome porta $($esc.LocalPort)"
                $script:AlertasEnviados[$chaveAlerta] = $true
            }
        }
    }
}

function Verificar-UsoCPU-RAM {
    # Detecta processos com uso anormal de CPU (possível cryptominer)
    $procsCPU = Get-Process | Sort-Object CPU -Descending | Select-Object -First 3
    foreach ($p in $procsCPU) {
        if ($p.CPU -gt 300 -and $p.Name -notmatch "antimalware|msmpeng|system") {
            $chave = "cpu_$($p.Name)"
            if ($chave -notin $script:AlertasEnviados.Keys) {
                Alerta "USO ELEVADO DE CPU: $($p.Name) (CPU: $([math]::Round($p.CPU))s) - possível cryptominer?"
                $script:AlertasEnviados[$chave] = $true
            }
        }
    }
}

# ----------------------------------------------------------
# INICIALIZAÇÃO
# ----------------------------------------------------------
Clear-Host
Write-Host "╔══════════════════════════════════════════════════════════╗" -ForegroundColor Green
Write-Host "║         MONITOR DE SEGURANÇA EM TEMPO REAL               ║" -ForegroundColor Green
Write-Host "╚══════════════════════════════════════════════════════════╝" -ForegroundColor Green
Write-Host ""
Write-Host "  Intervalo de verificação: ${IntervaloSegundos}s" -ForegroundColor Gray
Write-Host "  Log guardado em: $LogFicheiro" -ForegroundColor Gray
Write-Host "  Prima Ctrl+C para parar" -ForegroundColor Gray
Write-Host ""

# Inicializar lista de dispositivos conhecidos
$script:DispositivosConhecidos = [System.Collections.Generic.HashSet[string]]::new()
$arpInicial = arp -a 2>$null | Where-Object { $_ -match "(\d+\.\d+\.\d+\.\d+)\s+([\w-]+)" }
foreach ($linha in $arpInicial) {
    if ($linha -match "(\d+\.\d+\.\d+\.\d+)\s+([\w-]+)") {
        $script:DispositivosConhecidos.Add("$($Matches[1])|$($Matches[2])") | Out-Null
    }
}

# Estado inicial de ligações
$ligacoesIniciais = Obter-LigacoesActuais
foreach ($lig in $ligacoesIniciais) { $EstadoAnterior[$lig.Chave] = $lig }

Log "Monitor iniciado. $($DispositivosConhecidos.Count) dispositivos conhecidos na rede." "START" "Green"
Log "Monitorizando $($EstadoAnterior.Count) ligações TCP activas." "START" "Green"

# ----------------------------------------------------------
# LOOP PRINCIPAL
# ----------------------------------------------------------
while ($true) {
    try {
        Write-Host "." -NoNewline -ForegroundColor DarkGray  # pulso de vida
        Verificar-ProcessosSuspeitos
        Verificar-DNS
        Verificar-LoopbackSuspeito
        Verificar-UsoCPU-RAM

        # A cada 60s verifica novos dispositivos (mais lento)
        if ((Get-Date).Second -lt $IntervaloSegundos) {
            Verificar-NovosDispositivos
        }
    } catch {
        Log "Erro no ciclo de monitorização: $_" "ERRO" "DarkRed"
    }
    Start-Sleep -Seconds $IntervaloSegundos
}
