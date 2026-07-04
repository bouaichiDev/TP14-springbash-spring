# ens-springbash

TP — Application **Spring Boot** administrée par un ensemble de **scripts Bash**
(démarrage, arrêt, supervision, déploiement, healthcheck, archivage).
L'objectif pédagogique : comprendre le cycle de vie d'un serveur Spring Boot et
sa gestion via des commandes système sous Linux.

## Caractéristiques

- **Group** : `ma.ens`
- **Artifact** : `springbash`
- **Java** : 17
- **Packaging** : Jar
- **Dépendances** : Spring Web, Spring Data JPA, H2 Database, Lombok, Actuator

## Structure du projet

```
ens-springbash/
├── src/
│   ├── main/java/ma/ens/springbash/
│   └── main/resources/
├── pom.xml
├── scripts/
│   ├── run.sh            # Démarre l'application en arrière-plan
│   ├── stop.sh           # Arrête l'application
│   ├── logs.sh           # Affiche les 30 dernières lignes de logs
│   ├── deploy.sh         # Compile (JAR) et redéploie
│   ├── healthcheck.sh    # Teste la disponibilité (/actuator/health)
│   ├── archive-logs.sh   # Archive les logs (tar.gz daté)
│   └── update-server.sh  # Copie le JAR vers un serveur distant (scp)
├── logs/                 # Fichiers de logs générés
└── README.md
```

Cette structure sépare le **code applicatif** (`src/`) des **scripts
d'administration** (`scripts/`).

---

## Étape 1 — Création du projet

Projet généré via [https://start.spring.io](https://start.spring.io) :

| Paramètre   | Valeur                                        |
|-------------|-----------------------------------------------|
| Group       | `ma.ens`                                      |
| Artifact    | `springbash`                                  |
| Packaging   | Jar                                           |
| Langage     | Java                                          |
| Version     | 17 (ou supérieure)                            |
| Dépendances | Spring Web, Spring Data JPA, H2, Lombok       |

---

## Étape 2 — Configuration de base

Fichier `src/main/resources/application.properties` :

```properties
server.port=8085
spring.datasource.url=jdbc:h2:mem:testdb
spring.datasource.driver-class-name=org.h2.Driver
spring.jpa.hibernate.ddl-auto=create
spring.jpa.show-sql=true
```

L'application démarre sur le port **8085** avec une base **H2 en mémoire**.

| Propriété                            | Rôle                                              |
|--------------------------------------|---------------------------------------------------|
| `server.port=8085`                   | Port d'écoute du serveur Tomcat embarqué.         |
| `spring.datasource.url`              | URL de la base H2 en mémoire (`testdb`).          |
| `spring.datasource.driver-class-name`| Driver JDBC H2.                                   |
| `spring.jpa.hibernate.ddl-auto=create`| Recrée le schéma à chaque démarrage.             |
| `spring.jpa.show-sql=true`           | Affiche les requêtes SQL dans les logs.           |

---

## Étape 3 — Scripts d'administration

Les scripts sont écrits en **Bash** et pensés pour **Linux/WSL**.
Rendre les scripts exécutables une seule fois :

```bash
chmod +x scripts/*.sh
```

### `run.sh` — démarrage en arrière-plan

```bash
#!/bin/bash
echo "Démarrage de l'application Spring Boot..."
nohup mvn spring-boot:run > logs/app.log 2>&1 &
echo "Application démarrée avec succès (PID : $!)"
```

- `nohup` : empêche l'arrêt du processus à la fermeture du terminal.
- `> logs/app.log 2>&1` : redirige sortie standard **et** erreurs vers le log.
- `&` : exécution en arrière-plan.
- `$!` : PID du dernier processus lancé.

### `stop.sh` — arrêt du processus

```bash
#!/bin/bash
echo "Arrêt de l'application Spring Boot..."
PID=$(ps aux | grep 'spring-boot:run' | grep -v grep | awk '{print $2}')

if [ -z "$PID" ]; then
  echo "Aucun processus Spring Boot trouvé."
else
  kill -9 $PID
  echo "Processus $PID arrêté avec succès."
fi
```

- `ps aux` : liste les processus actifs.
- `grep 'spring-boot:run'` : filtre le processus Spring Boot.
- `awk '{print $2}'` : extrait le PID.
- `kill -9` : arrêt forcé. `[ -z "$PID" ]` : teste si le PID est vide.

### `logs.sh` — consultation des logs

```bash
#!/bin/bash
echo "Affichage des 30 dernières lignes de logs :"
tail -n 30 logs/app.log
```

- `tail -n 30` : affiche les 30 dernières lignes (analyse démarrage / erreurs).

### `deploy.sh` — build et déploiement

```bash
#!/bin/bash
echo "Compilation du projet Spring Boot..."
mvn clean package -DskipTests

echo "Déploiement de la nouvelle version..."
java -jar target/*.jar > logs/deploy.log 2>&1 &
echo "Nouvelle version déployée avec succès (PID : $!)"
```

- `mvn clean package -DskipTests` : compile et génère le JAR sans tests.
- `java -jar target/*.jar` : lance le JAR généré.

---

## Étape 4 — Exécution et validation

```bash
chmod +x scripts/*.sh      # permissions d'exécution
./scripts/run.sh           # démarrage
./scripts/logs.sh          # vérification des logs
#  → navigateur : http://localhost:8085
./scripts/stop.sh          # arrêt (libère le port)
```

Résultat attendu : l'application se lance sans erreur, les logs s'enregistrent
dans `logs/app.log`, et l'arrêt libère le port **8085**.

> **Remarque** : un `404` sur `http://localhost:8085/` est **normal** tant
> qu'aucun `@RestController` n'est défini — le serveur répond, donc il tourne.

---

## Étape 5 — Approfondissement (CI/CD)

### `healthcheck.sh` — disponibilité du service

```bash
#!/bin/bash
echo "Vérification de la disponibilité du service Spring Boot..."
curl -s http://localhost:8085/actuator/health
```

Renvoie `{"status":"UP"}` lorsque l'application est saine.
> Nécessite la dépendance **`spring-boot-starter-actuator`** (déjà ajoutée au
> `pom.xml`), sinon l'endpoint `/actuator/health` renvoie 404.

### `archive-logs.sh` — archivage des logs

```bash
#!/bin/bash
echo "Archivage des logs..."
tar -czf logs_$(date +%Y%m%d).tar.gz logs/
```

Crée une archive datée (ex. `logs_20260704.tar.gz`) du dossier `logs/`.

### `update-server.sh` — mise à jour d'un serveur distant

```bash
#!/bin/bash
echo "Mise à jour du serveur distant via SSH..."
scp target/app.jar user@serveur:/opt/apps/
```

Copie le JAR vers un serveur distant via `scp`.
> Adapter `user@serveur:/opt/apps/` à la vraie cible SSH. Le JAR généré
> s'appelle `springbash-0.0.1-SNAPSHOT.jar` (utiliser `target/*.jar` au besoin).

Ces extensions préparent l'intégration du projet dans un **pipeline CI/CD**.

---

## Récapitulatif des scripts

| Script                      | Rôle                                                | Compétence visée                       |
|-----------------------------|-----------------------------------------------------|----------------------------------------|
| `scripts/run.sh`            | Démarre l'app en arrière-plan (PID + logs).         | Processus & redirections de flux       |
| `scripts/stop.sh`           | Recherche le PID et arrête le processus.            | Processus & conditions Bash            |
| `scripts/logs.sh`           | Affiche les 30 dernières lignes de logs.            | Supervision & analyse de logs          |
| `scripts/deploy.sh`         | Compile le JAR et redéploie.                        | Automatisation du build & déploiement  |
| `scripts/healthcheck.sh`    | Teste `/actuator/health`.                           | Supervision applicative                |
| `scripts/archive-logs.sh`   | Archive les logs (`tar.gz` daté).                   | Gestion & rotation des logs            |
| `scripts/update-server.sh`  | Copie le JAR distant (`scp`).                       | Déploiement distant / CI-CD            |

---

## Lancer manuellement (sans les scripts)

```bash
# Via le wrapper Maven
./mvnw spring-boot:run

# Ou via le JAR généré
./mvnw clean package -DskipTests
java -jar target/springbash-0.0.1-SNAPSHOT.jar
```

Application disponible sur **http://localhost:8085**

---

## Notes d'exécution sous Windows

Les scripts sont conçus pour **Linux/WSL**. Sous **Git Bash** (Windows) :

- `mvn` doit être installé, ou remplacer `mvn` par `./mvnw` (wrapper fourni).
- `stop.sh` ne fonctionne pas tel quel : `ps aux` n'expose pas les arguments
  Java sous Git Bash, donc le `grep 'spring-boot:run'` ne trouve rien. Utiliser
  **WSL** pour un comportement conforme au TP, ou arrêter via
  `netstat -ano | grep 8085` puis `taskkill /PID <pid> /F`.
- Le projet fournit un **JDK 17** via `JAVA_HOME` : le wrapper `./mvnw`
  l'utilise automatiquement.
