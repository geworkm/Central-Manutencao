# Central de Manutenção

Menu em PowerShell para manutenção de Windows: reparo (CHKDSK/SFC/DISM), instalação de programas base com barra de progresso, Office (KMS/ODT), Win11Debloat e remoção de bloatwares.

## Como usar
- **Atalho:** baixe `Abrir-Central-Manutencao.bat` e dê dois cliques.
- **PowerShell:**
```powershell
irm 'https://raw.githubusercontent.com/geworkm/Central-Manutencao/main/Central-Manutencao.ps1' -OutFile "$env:TEMP\Central-Manutencao.ps1"; powershell -NoProfile -ExecutionPolicy Bypass -File "$env:TEMP\Central-Manutencao.ps1"
```

O script pede permissão de Administrador ao iniciar.
