<div class="cover">

**Université de Sfax**

**Institut Supérieur d'Informatique et de Multimédia de Sfax (ISIMS)**

Matière : DevSecOps – Intégration d'outils de sécurité dans un pipeline CI/CD

<h1 class="title">Mise en place d'un pipeline de sécurité DevSecOps pour une application FastAPI avec Semgrep, Trivy et OWASP ZAP</h1>

Réalisé par : **[Nom et prénom]**

Classe / Groupe : **[Classe]**

Encadré par : **[Nom de l'enseignant]**

Année universitaire : **[Année universitaire]**

Dépôt : <https://github.com/najmedine23/tp2devops>

</div>

# 1. Introduction générale

Dans un cycle DevOps classique, le code est construit, testé et livré rapidement. La sécurité est souvent vérifiée tard, ce qui rend les corrections coûteuses. Le **DevSecOps** consiste à intégrer des contrôles de sécurité automatiques dans le pipeline, à chaque modification du code (« shift left »).

Ce travail part d'une application FastAPI issue des travaux pratiques, qui disposait déjà d'une intégration continue (qualité et tests), et lui ajoute trois contrôles de sécurité.

# 2. Objectifs du projet

- Étendre le pipeline GitHub Actions existant sans casser ses fonctionnalités.
- Analyser le code source (SAST), les dépendances et la configuration (SCA), puis l'application en cours d'exécution (DAST).
- Définir des seuils de blocage (*security gates*) clairs.
- Produire des rapports et corriger des vulnérabilités réelles.

# 3. Présentation de DevSecOps

| Notion | Définition |
|---|---|
| DevOps | Collaboration entre développement et exploitation, avec automatisation de la livraison. |
| DevSecOps | DevOps où la sécurité est automatisée et partagée par toute l'équipe. |
| CI (intégration continue) | Chaque modification est construite et vérifiée automatiquement. |
| CD (livraison / déploiement continu) | La version validée est livrée, voire déployée, automatiquement. |
| Pipeline CI/CD | Suite d'étapes automatiques déclenchées par un évènement (push, pull request). |
| SAST | Analyse du code source sans l'exécuter. |
| SCA | Recherche de vulnérabilités connues (CVE) dans les composants tiers. |
| DAST | Test de l'application en fonctionnement, à travers HTTP. |
| Security gate | Règle qui fait échouer le pipeline au-delà d'un niveau de risque. |

Ce projet couvre la partie **CI** et sécurité. Il ne réalise **pas** de déploiement continu (CD).

# 4. Présentation des outils

- **GitHub Actions** : service d'automatisation de GitHub. Les étapes sont décrites en YAML dans `.github/workflows/ci.yml`.
- **Semgrep** (SAST) : recherche des motifs de code dangereux à partir de règles. Jeux utilisés : `p/python`, `p/security-audit`, `p/secrets`.
- **Trivy** (SCA, secrets, configuration) : compare les versions du fichier `uv.lock` à une base de CVE, cherche des secrets exposés et des erreurs dans le `Dockerfile`.
- **OWASP ZAP** (DAST) : proxy de test de sécurité. Le mode *baseline* est **passif** : il observe les réponses sans lancer d'attaque.

# 5. Application FastAPI utilisée

API de TP (« Task Management API »), forkée depuis le dépôt `MahranHadjSalah/tp2devops`. Le code applicatif (`main.py`) n'a pas été modifié.

| Méthode et route | Rôle |
|---|---|
| `GET /` | Vérifie que l'API répond |
| `GET /greeting?name=` | Salutation, nom d'hôte et adresse IP du serveur |
| `GET /addition`, `GET /soustraction` | Calculs sur deux entiers |
| `POST /multiply`, `POST /divide` | Calculs ; division par zéro : HTTP 400 |
| `GET /items` | Liste les éléments (en mémoire) |
| `DELETE /remove/{id}` | Supprime un élément ; inconnu : HTTP 404 |

L'application démarre avec `uvicorn main:app`. Les 13 tests de `test_main.py` couvrent les routes, les cas d'erreur et le calcul d'IP sans réseau.

**CI existante :** `pylint` (note 10/10 exigée), puis `run-test` (pytest, rapport JUnit) et `calculate-coverage`.

# 6. Architecture de la solution

```
push / pull request / lancement manuel
      |
      +--> pylint --+--> run-test --+--> zap     (DAST)
      |             |               +--> docker  (build + test)
      |             +--> calculate-coverage
      +--> semgrep   (SAST)
      +--> trivy     (SCA, secrets, configuration)
```

Semgrep et Trivy sont indépendants des tests : un échec n'empêche pas les autres analyses.

| Outil | Rapporte | Bloque le pipeline si |
|---|---|---|
| Semgrep | toutes les sévérités | au moins un résultat de sévérité ERROR |
| Trivy | toutes les sévérités | une CVE HIGH ou CRITICAL corrigeable, ou un autre résultat de ce niveau |
| ZAP | toutes les alertes | une règle de niveau FAIL ou une erreur du scan (les avertissements ne bloquent pas, option `-I`) |

# 7. Installation et configuration

Environnement local : Kali Linux 2025.4, Intel i5-7200U, 8 Go de RAM. Les outils étaient **déjà installés** : Git, GitHub CLI, uv, Docker, Semgrep 1.167.0, Trivy 0.71.1, ZAP 2.16.1.

```bash
gh repo fork MahranHadjSalah/tp2devops --clone=false
gh repo clone najmedine23/tp2devops && cd tp2devops
uv venv .venv && source .venv/bin/activate
uv pip install -r requirements.txt
```

Fichiers ajoutés ou modifiés : `ci.yml` (étendu), `zap/openapi_hook.py`, `zap/local-plan.yaml`, `Dockerfile`, `.dockerignore`, `uv.lock` (correctifs).

# 8. Implémentation du pipeline

- Déclencheurs : `push`, `pull_request`, `workflow_dispatch`.
- Actions épinglées par **SHA de commit**, pour qu'un tag déplacé ne change pas le code exécuté.
- Permissions minimales (`contents: read`).
- ZAP : une API JSON n'a pas de liens à parcourir. Le *hook* `openapi_hook.py` importe `/openapi.json` pour que ZAP connaisse les routes.
- Docker (optionnel) : image `python:3.12-slim`, versions de `uv.lock`, utilisateur non root, `HEALTHCHECK`. L'image est construite et testée **sur GitHub Actions uniquement**.

# 9. Tests réalisés

| Test | Commande | Résultat réel |
|---|---|---|
| Tests avant modification | `pytest -v --cov=.` | 13/13 réussis, couverture 100 % |
| Qualité | `pylint --fail-under=10` | 10,00/10 |
| SAST | `semgrep scan --config p/python ...` | 1 résultat |
| SCA (avant correction) | `trivy fs --scanners vuln,secret,misconfig .` | 3 CVE |
| SCA (après correction) | même commande | 1 CVE (MEDIUM), Dockerfile : 0 |
| Santé HTTP | `curl -i http://127.0.0.1:8000/` | 200 OK |
| DAST local | `zaproxy -cmd -autorun zap/local-plan.yaml` | 2 alertes Low |
| DAST sur GitHub | ZAP baseline | 0 High, 0 Medium, 3 Low, 2 informatives |
| Tests après correction | `pytest --cov=.` | 13/13 réussis, couverture 100 % |

# 10. Résultats obtenus

## 10.1 Semgrep

Règle `wildcard-cors` (`main.py:16`) : `allow_origins=["*"]` autorise n'importe quel site à appeler l'API. **Non corrigé** pour conserver le comportement de l'application. Correction recommandée : lister les origines autorisées. Le résultat n'est pas de sévérité ERROR, il ne bloque donc pas.

## 10.2 Trivy

| Paquet | CVE | Sévérité | Version | État |
|---|---|---|---|---|
| certifi | CVE-2026-144304 | CRITICAL | 2026.7.22 → 2026.11.20 | corrigé |
| dnspython | CVE-2026-128089 | HIGH | 2.9.0 → 2.9.2 | corrigé |
| opentelemetry-api | CVE-2026-126360 | MEDIUM | 1.45.1 (corrigée en 1.45.2) | restant |

## 10.3 OWASP ZAP

- **Private IP Disclosure** (Low) : `/greeting` renvoie l'adresse IP du serveur. Correction recommandée : ne plus l'exposer.
- **X-Content-Type-Options manquant** (Low) : ajouter l'en-tête `nosniff`.
- **Cross-Origin-Resource-Policy manquant** (Low, scan GitHub).
- Deux alertes informatives sur la mise en cache.

Ces points ne sont pas corrigés dans ce travail.

## 10.4 La security gate en action

| Exécution | Commit | Résultat |
|---|---|---|
| [48629656965](https://github.com/najmedine23/tp2devops/actions/runs/48629656965) | ajout du pipeline | **Échec** : Trivy bloque (CRITICAL et HIGH) |
| [48632071149](https://github.com/najmedine23/tp2devops/actions/runs/48632071149) | mise à jour des dépendances | **Succès** : tous les jobs |

# 11. Captures d'écran

![Figure 1 – API FastAPI : réponses HTTP](../screenshots/02-fastapi-endpoints.png)

![Figure 2 – Dockerfile](../screenshots/03-dockerfile.png)

![Figure 3 – Jobs du workflow GitHub Actions](../screenshots/04-workflow-file.png)

![Figure 4 – Tests Pytest et couverture](../screenshots/08-pytest.png)

![Figure 5 – Semgrep](../screenshots/05-semgrep.png)

![Figure 6 – Trivy après correction](../screenshots/06-trivy-after-fix.png)

![Figure 7 – Journal du scan ZAP local](../screenshots/07-zap-local-run.png)

![Figure 8 – Rapport ZAP local (adresse IP masquée)](../screenshots/07b-zap-report.png)

![Figure 9 – Pipeline bloqué par Trivy](../screenshots/09a-actions-web-failed.png)

![Figure 10 – Détail du job en échec](../screenshots/09a-run-gate-failed.png)

![Figure 11 – Pipeline réussi](../screenshots/09b-actions-web-success.png)

![Figure 12 – Détail de l'exécution réussie](../screenshots/09b-run-success.png)

![Figure 13 – Structure finale du dépôt (avant ajout de la documentation)](../screenshots/10-final-structure.png)

# 12. Difficultés rencontrées

- Machine très chargée (d'autres conteneurs et une construction Docker en parallèle) : analyses locales lentes.
- Interruptions réseau : certaines captures et requêtes ont dû être relancées.
- ZAP baseline découvre mal une API JSON : résolu par l'import OpenAPI.
- La mise à jour ciblée d'`opentelemetry-api` n'a pas été appliquée par `uv` ; la CVE MEDIUM reste documentée.

# 13. Limites de la solution

- DAST passif, sans authentification ; pas de recherche active d'injections.
- La CI installe `requirements.txt` (versions non fixées) alors que Trivy analyse `uv.lock` : les versions testées peuvent différer. L'image Docker, elle, utilise `uv.lock`.
- L'image Docker n'est pas analysée par Trivy (seulement le `Dockerfile` et le dépôt).
- Seul le déclencheur `push` a été exécuté ; `pull_request` et le lancement manuel sont configurés mais non testés.
- `.gitlab-ci.yml` ne contient pas les étapes de sécurité.
- Pas de déploiement (CD).

# 14. Conclusion

Le pipeline existant a été étendu avec Semgrep, Trivy et OWASP ZAP. La security gate a bloqué une version contenant des dépendances vulnérables, puis a accepté la version corrigée, sans modifier le code de l'application ni casser les tests. Les perspectives sont de restreindre le CORS, d'ajouter les en-têtes de sécurité, de masquer l'IP et d'analyser l'image Docker.
