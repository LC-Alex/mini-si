# Preuves

De vraies sorties, relevées le 24/12/2026 et raccourcies.

## Le labo est complet

`ansible-playbook verifier.yml`, depuis adm01 : l'intranet, le DNS et l'annuaire répondent, srv01 ne joint pas adm01 en SSH, et Wazuh voit les quatre machines.

```text
PLAY RECAP
adm01     : ok=2    changed=0    unreachable=0    failed=0
srv01     : ok=1    changed=0    unreachable=0    failed=0
wazuh01   : ok=3    changed=0    unreachable=0    failed=0
```

`terraform plan`, après la dernière reconstruction de srv01 :

```text
No changes. Your infrastructure matches the configuration.
```

## pc01 est isolé

Connexions essayées depuis pc01 :

| Destination | Port | Résultat |
|---|---|---|
| dc01, DNS | 53 | ouvert |
| srv01, intranet | 80 | ouvert |
| wazuh01, agent | 1514 | ouvert |
| srv01, SSH | 22 | bloqué |
| adm01, SSH | 22 | bloqué |
| wazuh01, SSH | 22 | bloqué |
| fw01, administration | 443 | bloqué |

## Wazuh a vu les événements

Extraits de `alerts.json` :

| Heure (UTC) | Machine | Règle | Niveau | Description |
|---|---|---|---|---|
| 11:50:51 | DC01 | 60154 | 12 | Administrators Group Changed |
| 11:55:19 | srv01 | 550 | 7 | Integrity checksum changed. |
| 11:58:23 | PC01 | 60122 | 5 | Logon Failure - Unknown user or bad password |

## srv01 est reconstruit

```text
  # proxmox_virtual_environment_container.linux["srv01"] will be replaced, as requested
Plan: 1 to add, 0 to change, 1 to destroy.
Apply complete! Resources: 1 added, 0 changed, 1 destroyed.
srv01     : ok=20   changed=17   unreachable=0    failed=0
Restauration réussie
```
