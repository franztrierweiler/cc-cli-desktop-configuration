# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Objet du dépôt

Ensemble de configurations et d'outils pour configurer Claude Code CLI et Claude Code Desktop, sous Windows et macOS.
Tout outil ou script doit fonctionner sur les deux systèmes, ou être fourni en deux variantes.

## État actuel

Scripts PowerShell sous `windows/` (Windows PowerShell 5.1) ; modules partagés dans `windows/lib/`.
Les fichiers `.ps1` et `.psm1` sont enregistrés en UTF-8 avec BOM, pour que les accents et les caractères `▒` `·` s'affichent dans PowerShell 5.1.
Exception : `windows/bootstrap.ps1` est sans BOM, car il est exécuté par `irm | iex`, qui lirait le BOM comme du texte.
Tests (Pester 3.4, fourni avec Windows) : `powershell -NoProfile -Command "Invoke-Pester windows/tests"`.
Scripts bash sous `macos/`, compatibles bash 3.2 (version livrée avec macOS) : pas de tableau associatif ni de `mapfile`. Tests : `bash macos/tests/run-tests.sh`.
Le format chiffré (`v1:...`) est commun : `windows/lib/CcAuditSecret.psm1` chiffre, `macos/lib/secret.sh` déchiffre les mêmes valeurs.
