# Lecture des sorties JSON de « claude plugin » (via node, installé en phase 2). Compatible bash 3.2. À sourcer.

ccaudit_valid_url() { # url → retour 0 si https://
  case "$1" in https://*[!\ ]*) case "$1" in *' '*) return 1 ;; esac; return 0 ;; *) return 1 ;; esac
}

ccaudit_marketplace_plugins() { # json_list nom [installed] : un identifiant par ligne, trié
  CCAUDIT_J="$1" CCAUDIT_N="$2" CCAUDIT_I="$3" node -e '
    const d = JSON.parse(process.env.CCAUDIT_J), s = "@" + process.env.CCAUDIT_N;
    let ids = (d.installed || []).map(p => p.id);
    if (process.env.CCAUDIT_I !== "installed") ids = ids.concat((d.available || []).map(p => p.pluginId));
    [...new Set(ids.filter(i => i && i.endsWith(s)))].sort().forEach(i => console.log(i));
  '
}

ccaudit_marketplace_name() { # json_marketplaces url → nom ou rien
  CCAUDIT_J="$1" CCAUDIT_U="$2" node -e '
    const norm = u => (u || "").replace(/\/+$/, "").toLowerCase();
    const m = JSON.parse(process.env.CCAUDIT_J).find(x => x.url && norm(x.url) === norm(process.env.CCAUDIT_U));
    if (m) console.log(m.name);
  '
}

ccaudit_cli_outcome() { # sortie d'une commande « claude plugin ... --json » → outcome|message|marketplace
  CCAUDIT_O="$1" node -e '
    const lines = process.env.CCAUDIT_O.split(/\r?\n/);
    const j = lines.filter(l => /^\s*\{/.test(l)).pop();
    try { const o = JSON.parse(j); console.log([o.outcome, o.message, o.marketplace].map(v => v || "").join("|")); }
    catch { console.log("error|" + (lines.filter(l => l.trim()).pop() || "") + "|"); }
  '
}
