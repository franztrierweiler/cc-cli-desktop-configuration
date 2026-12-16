# Affichage commun aux scripts SDD-IA : bannière, lignes de statut, barres de progression en damier.

$script:Filled = '▒'
$script:Empty  = '·'
$script:LabelWidth = 22

function Get-SddIaBanner {
  param([Parameter(Mandatory)][string]$Version)
  $rule = '=' * 78
  $subtitle = '  Poste Windows pour Azure DevOps (<organisation>)'
  $tag = "v$Version"
  @(
    $rule
    ' ___  ___   ___        ___    _               _    _   _  ___   ___  _____'
    '/ __||   \ |   \  ___ |_ _|  /_\     ___     /_\  | | | ||   \ |_ _||_   _|'
    '\__ \| |) || |) ||___| | |  / _ \   |___|   / _ \ | |_| || |) | | |   | |'
    '|___/|___/ |___/      |___|/_/ \_\         /_/ \_\ \___/ |___/ |___|  |_|'
    ''
    $subtitle + (' ' * [math]::Max(1, 78 - $subtitle.Length - $tag.Length)) + $tag
    $rule
  )
}

function Format-SddIaProgressBar {
  param(
    [Parameter(Mandatory)][int]$Done,
    [Parameter(Mandatory)][int]$Total,
    [int]$Width = 30
  )
  if ($Total -le 0 -or $Done -ge $Total) { $cells = $Width; $pct = 100 }
  else {
    $d = [math]::Max(0, $Done)
    $cells = [int][math]::Floor($Width * $d / $Total)
    $pct = [int][math]::Floor(100 * $d / $Total)
  }
  '[' + ($script:Filled * $cells) + ($script:Empty * ($Width - $cells)) + '] ' + ('{0,3}%' -f $pct)
}

function Format-SddIaStatusLine {
  param(
    [Parameter(Mandatory)][ValidateSet('OK', 'WARN', 'FAIL', 'INFO')][string]$Status,
    [Parameter(Mandatory)][AllowEmptyString()][string]$Message
  )
  '  ' + ("[$Status]").PadRight(8) + $Message
}

function Format-SddIaStepLine {
  param(
    [Parameter(Mandatory)][string]$Label,
    [Parameter(Mandatory)][int]$Done,
    [Parameter(Mandatory)][int]$Total,
    [AllowEmptyString()][string]$Note = ''
  )
  $head = ($Label + ' ').PadRight($script:LabelWidth, '.')
  ('  ' + $head + ' ' + (Format-SddIaProgressBar -Done $Done -Total $Total) + '   ' + $Note).TrimEnd()
}

function Write-SddIaStepProgress {
  param(
    [Parameter(Mandatory)][string]$Label,
    [Parameter(Mandatory)][int]$Done,
    [Parameter(Mandatory)][int]$Total,
    [AllowEmptyString()][string]$Note = ''
  )
  $line = Format-SddIaStepLine -Label $Label -Done $Done -Total $Total -Note $Note
  Write-Host ("`r" + $line.PadRight(100)) -NoNewline
  if ($Done -ge $Total) { Write-Host '' }
}

Export-ModuleMember -Function Get-SddIaBanner, Format-SddIaProgressBar, Format-SddIaStatusLine, Format-SddIaStepLine, Write-SddIaStepProgress
