# cc-cli-desktop-configuration

![Claude Code](https://img.shields.io/badge/Claude_Code-D97757?logo=claude&logoColor=white)
![Windows](https://img.shields.io/badge/Windows-0078D4?logo=data:image/svg%2bxml;base64,PHN2ZyB4bWxucz0iaHR0cDovL3d3dy53My5vcmcvMjAwMC9zdmciIHZpZXdCb3g9IjAgMCAyNCAyNCI+PHBhdGggZmlsbD0id2hpdGUiIGQ9Ik0wIDBoMTEuNHYxMS40SDB6TTEyLjYgMEgyNHYxMS40SDEyLjZ6TTAgMTIuNmgxMS40VjI0SDB6TTEyLjYgMTIuNkgyNFYyNEgxMi42eiIvPjwvc3ZnPg==)
![macOS](https://img.shields.io/badge/macOS-000000?logo=apple&logoColor=white)
![Linux](https://img.shields.io/badge/Linux-FCC624?logo=linux&logoColor=black)

Ensemble de configuration et d'outils pour configurer Claude Code CLI et Claude Code Desktop, sous Windows et macOS.

## Arborescence

```
.
├── commons/      Fichiers communs à tous les systèmes
├── linux/        Fichiers propres à Linux
├── macos/        Fichiers propres à macOS
└── windows/      Fichiers propres à Windows
    └── configure-git-azure-devops.ps1
```

## Fichiers

### `windows/configure-git-azure-devops.ps1`

Configure Git Credential Manager pour que Git s'authentifie à Azure DevOps avec la session Windows (Entra ID), sans demander d'identifiant.

Le script vérifie que le poste est joint à Entra ID et retire l'éventuel forçage du fournisseur générique. Il active ensuite l'authentification par la session Windows, efface l'identifiant déjà enregistré pour l'organisation `<organisation>` et teste l'accès au dépôt `<projet>/<depot>`.

Exécution, depuis PowerShell :

```powershell
.\windows\configure-git-azure-devops.ps1
```
