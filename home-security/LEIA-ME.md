# Toolkit de Segurança Doméstica — Windows 10

Scripts PowerShell para proteger a sua rede doméstica e investigar acessos suspeitos.

## Como usar

**Passo 1 — Abrir PowerShell como Administrador:**
Clique no menu Iniciar → escreva `PowerShell` → clique direito → "Executar como Administrador"

**Passo 2 — Permitir execução de scripts (apenas uma vez):**
```powershell
Set-ExecutionPolicy RemoteSigned -Scope CurrentUser
```

**Passo 3 — Navegar para a pasta:**
```powershell
cd C:\caminho\para\home-security
```

---

## Scripts disponíveis

### `1_AuditoriaRede.ps1` — Auditoria completa
Analisa o estado da sua rede e detecta anomalias:
- IPs e interfaces de rede
- Gateway e DNS (detecta alterações suspeitas)
- Ligações TCP activas e processos associados
- Programas configurados para iniciar com o Windows
- Serviços desconhecidos em execução
- Dispositivos na rede local (tabela ARP)

```powershell
.\1_AuditoriaRede.ps1
```

---

### `2_Barreira.ps1` — Barreira de segurança (Firewall)
Activa protecções no Windows:
- Activa Windows Firewall em todos os perfis
- Bloqueia portas usadas por RATs, spyware e backdoors
- Desactiva Remote Desktop, Remote Registry, WinRM
- Configura DNS seguros (Cloudflare/Google)
- Desactiva NetBIOS
- Activa auditoria de segurança

```powershell
.\2_Barreira.ps1
```

---

### `3_Monitor.ps1` — Vigilância em tempo real
Monitoriza continuamente e alerta para:
- Novas ligações externas suspeitas
- Portas de backdoor abertas
- Novos dispositivos na rede
- Processos com uso elevado de CPU (possível cryptominer)
- Alterações de DNS

```powershell
.\3_Monitor.ps1
# Com som nos alertas:
.\3_Monitor.ps1 -SomAlertas
# Com intervalo diferente (30s):
.\3_Monitor.ps1 -IntervaloSegundos 30
```

---

### `4_InvestigarMensagens.ps1` — Investigar problemas
Diagnostica por que recebe mensagens estranhas ou perde internet:
- Detecta proxy não autorizado
- Verifica ficheiro HOSTS (redirecionamentos DNS)
- Testa conectividade internet
- Detecta adaptadores VPN/túnel ocultos
- Verifica software de captura de rede (sniffing)
- Analisa logs de eventos de rede

```powershell
.\4_InvestigarMensagens.ps1
```

---

## Ordem recomendada

1. Execute `4_InvestigarMensagens.ps1` para perceber o problema actual
2. Execute `1_AuditoriaRede.ps1` para ver o estado completo
3. Execute `2_Barreira.ps1` para activar as protecções
4. Deixe `3_Monitor.ps1` a correr em background para vigilância contínua

## Notas de segurança

- Mude sempre a password do router (use pelo menos 12 caracteres)
- Use WPA2 ou WPA3 no WiFi
- Mantenha o Windows Update activo
- O Windows Defender é suficiente para uso doméstico
