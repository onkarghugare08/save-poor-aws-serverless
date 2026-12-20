# Save Poor: food and clothes donation platform

[![pipeline](https://github.com/onkarghugare08/save-poor-aws-serverless/actions/workflows/pipeline.yml/badge.svg)](https://github.com/onkarghugare08/save-poor-aws-serverless/actions/workflows/pipeline.yml)

![Java](https://img.shields.io/badge/Java-17-orange) ![Servlets/JSP](https://img.shields.io/badge/Servlets%20%2F%20JSP-3.1-blue) ![PostgreSQL](https://img.shields.io/badge/PostgreSQL-17-336791) ![Tomcat](https://img.shields.io/badge/Tomcat-9-yellow) ![Terraform](https://img.shields.io/badge/Terraform-AWS-7B42BC) ![AWS](https://img.shields.io/badge/AWS-Lambda%20%7C%20RDS%20%7C%20CloudFront-FF9900)

A web app for a small NGO in Gadhinglaj. Donors list spare food and clothes and book a pickup, and NGO staff manage pickups from a dashboard.

Built with Java Servlets, JSP and PostgreSQL, and designed to run on AWS. Terraform builds the infrastructure, and GitHub Actions tests and deploys every push while the deployment is on.

> **The AWS deployment is switched off to save cost.** It ran on AWS in December 2026; the screenshots below are from it. You can [run the app locally](#run-it-locally) with Docker, or [start it on AWS](#run-it-on-aws) and [delete it again](#delete-everything-from-aws) when you are done.

> **Portfolio project.** Please don't enter real personal details. Payments run in demo mode, and no real money is taken.

![Home page](docs/screenshots/home.png)

## At a glance

- **The whole workflow in one place:** from setup to code, deploy, visitor and incident (see [How it works, start to finish](#how-it-works-start-to-finish))
- **Runs on AWS without servers to manage:** CloudFront, S3, Lambda (container image) and a private RDS PostgreSQL database, all defined in Terraform (see [Running on AWS](#running-on-aws))
- **Automatic, keyless deployments:** every push to `main` is tested, scanned and deployed with short-lived credentials (see [CI/CD pipeline](#cicd-pipeline))
- **Monitored:** a budget, six alarms, an outside uptime check and a [runbook](docs/runbook.md)
- **Optional AI incident reports:** when an alarm fires, Claude can suggest the likely cause and next steps; off by default (see [Where AI is used](#where-ai-is-used))
- **Full-stack Java web app:** 18 servlets and helper classes, 24 JSP pages and 8 PostgreSQL tables
- **Two roles with separate dashboards:** donors manage their own listings, and staff manage every donation, pickup and payment
- **Built with security in mind:** a deny-by-default auth filter, PBKDF2 password hashing, CSRF tokens, prepared statements, escaped output and security headers (see [Security](#security))
- **Migrated from MySQL to PostgreSQL** and given a redesigned interface
- **Separate frontend, backend and database services:** they run on isolated networks, and one command starts them all (see [Architecture](#architecture))
- **No frameworks:** routing, sessions, auth and database access are written directly against the Servlet API and JDBC, so they show how a Java web app works without Spring

## What this project shows

| Skill | Where to look |
|---|---|
| Servlet request handling and sign-in | `backend/src/main/java/ngo/Login.java`, `UserLogin.java`, `Registration.java` |
| Sessions, CSRF tokens and flash messages | `backend/src/main/java/ngo/Auth.java` |
| Access control through a servlet filter | `backend/src/main/java/ngo/AuthFilter.java` |
| Secure password storage | `backend/src/main/java/ngo/Passwords.java` (PBKDF2-HMAC-SHA256, salted) |
| JDBC and SQL schema design | `backend/src/main/java/ngo/Db.java`, `backend/src/main/resources/db/migration/` |
| Server-rendered UI with shared layout fragments | `backend/src/main/webapp/*.jsp`, `WEB-INF/jspf/` |
| Configuration kept out of the code | `WEB-INF/web.xml`, overridden by environment variables in Docker |
| Unit and end-to-end testing | `backend/src/test/java/ngo/`, `tests/smoke-test.sh` |
| Container security scanning | `tests/scan.sh` (Trivy) |
| CI/CD with no stored cloud keys | `.github/workflows/pipeline.yml`, `infra/bootstrap/github.tf` (GitHub OIDC, scoped deploy role) |
| Infrastructure as code | `infra/` (Terraform: Lambda, RDS, S3, CloudFront) |
| Monitoring and incident response | `infra/monitoring/`, `.github/workflows/uptime.yml`, `docs/runbook.md` |
| AI-assisted incident reports (optional) | `assistant/handler.py`, `infra/monitoring/assistant.tf` |
| Containerised services and networking | `frontend/`, `backend/` (one Dockerfile each), `compose.yaml` |

## How it works, start to finish

```mermaid
flowchart TD
    subgraph one [1. Set up once]
        T[Terraform] --> AWS[AWS: network, database,<br/>Lambda, S3, CloudFront]
    end
    subgraph two [2. Every code change]
        G[git push] --> CI[GitHub Actions:<br/>build, test, scan]
        CI -->|all passed| DEP[Deploy and test<br/>the live site]
    end
    subgraph three [3. Every visitor]
        U[Browser] --> CF[CloudFront]
        CF --> APP[Backend on Lambda]
        APP --> DB[(PostgreSQL)]
    end
    subgraph four [4. When something breaks]
        AL[Alarm] --> R[Incident report<br/>by email]
        R --> FIX[Runbook: fix or roll back]
    end
    AWS --> G
    DEP --> U
    APP -.-> AL
    FIX -.-> G
```

### 1. Set up once

| Step | Command | Result |
|---|---|---|
| 1 | `bash scripts/aws-bootstrap.sh` | Storage for the Terraform state, a private image repository, and the role GitHub uses to deploy |
| 2 | `bash scripts/deploy-aws.sh` | The whole site: network, database, backend, static files and CloudFront |
| 3 | Add the repository's variables and secrets on GitHub | Automatic deployments work from now on |
| 4 | `bash scripts/build-assistant.sh`, then `terraform apply` in `infra/monitoring` | Budget, alarms and the incident assistant |

The Terraform steps show their plan and ask before they create anything. All the commands, including how to delete everything, are in [Run it on AWS](#run-it-on-aws). To try the app without AWS, see [Run it locally](#run-it-locally).

### 2. From code to the live site

1. A change is pushed to `main`.
2. GitHub Actions builds the Docker images; the unit tests run inside the build.
3. It starts the full stack, runs the smoke test like a real visitor, and scans for vulnerabilities. The Terraform code is checked at the same time.
4. If anything fails, it stops here and the live site stays as it was.
5. If everything passes, it gets temporary AWS credentials, pushes the backend image to ECR and updates Lambda with Terraform.
6. It uploads the static files to S3 and refreshes CloudFront.
7. When the new backend starts, Flyway applies any new database changes.
8. The smoke test runs again, this time on the live site.

Details: [CI/CD pipeline](#cicd-pipeline).

### 3. From a visitor to the database

1. The browser opens the site through CloudFront, over HTTPS.
2. CloudFront answers CSS, images and static pages from S3. It sends pages and forms to the backend on Lambda, with a secret header.
3. `AuthFilter` checks every request: did it come through CloudFront, is the form's CSRF token valid, and is this person allowed here?
4. A servlet checks the input and reads or writes PostgreSQL. A JSP page shows the result.

**A donation, as an example:**

```mermaid
sequenceDiagram
    actor Donor
    participant App as Website
    participant DB as PostgreSQL
    actor Staff as NGO staff
    Donor->>App: Create an account and sign in
    App->>DB: Save the account (hashed password)
    Donor->>App: List spare food or clothes
    App->>DB: Save the listing
    Donor->>App: Book a pickup date and time
    App->>DB: Save the pickup
    Staff->>App: Sign in and open the dashboard
    App->>DB: Read listings and pickups
    App-->>Staff: Donor, address, date and phone link
    Staff->>Donor: Call and collect the donation
```

### 4. When something breaks

1. CloudWatch raises an alarm, for example when the backend crashes or the database stops. A separate check opens the site from outside AWS every 15 minutes.
2. The incident assistant collects the error logs, metrics, database status and recent deploys, and emails them with the advice for that alarm.
3. The [runbook](docs/runbook.md) has the exact commands. A bad change is undone with `git revert` and a push, which goes through the same pipeline.

## Features

**For donors**
- Create an account and sign in
- List food (type, servings, good-until date) or clothes (type, condition, quantity)
- Book a pickup date and time for volunteers to collect
- See and edit your own listings, and only your own
- Pledge money by UPI. In demo mode the payment step is simulated.
- Send a thank-you note or feedback

**For NGO staff**
- A sidebar dashboard with live counts
- Food and clothes donations and pickups shown as editable tables, with a click-to-call phone link for each donor
- Confirm UPI gifts: change each from pledged to received or cancelled
- Read feedback and contact-form messages

**Home page**
- A "Stories" section that plays YouTube videos listed in `web.xml`. The player only loads when a visitor presses play.

| Donor: list food | Staff: food pickups |
|---|---|
| ![Donate food form](docs/screenshots/donor-donate-food.png) | ![Staff pickups dashboard](docs/screenshots/staff-pickups.png) |

## Security

- **Access control:** a servlet filter checks every request. Staff pages need a staff sign-in and donor pages a donor sign-in, and anything not listed is denied by default. Donors can only change their own rows.
- **SQL injection:** every query uses a `PreparedStatement`.
- **Passwords:** stored as PBKDF2-HMAC-SHA256 hashes with a random salt and 120,000 iterations. Older plain-text passwords are upgraded to a hash the next time the user signs in.
- **Staff login:** the staff password is stored only as a hash. The live site uses its own private one, not the demo login below.
- **Forms:** every form carries a CSRF token. Signing in starts a new session, which prevents session fixation.
- **Output and headers:** HTML output is escaped, and the app sends security headers (`X-Frame-Options`, `X-Content-Type-Options`, `Referrer-Policy`). Signed-in pages are marked `no-store` so browsers don't cache them.
- **Errors:** missing pages and server errors show a friendly error page instead of a stack trace.

## Tech stack

| Layer | Technology |
|---|---|
| Backend | Java 17, Servlets 3.1 / JSP (`javax.servlet`) |
| Server | Apache Tomcat 9. Tomcat 10+ uses `jakarta.*` and won't run this app. |
| Database | PostgreSQL 17 via JDBC; tables are created and upgraded by Flyway |
| Build | Maven (`backend/pom.xml`) builds the WAR |
| Frontend | JSP, plain CSS and a little JavaScript; fonts: Bricolage Grotesque and Hind |
| Containers | Docker Compose: frontend (Nginx), backend (Tomcat 9), database (PostgreSQL 17) |
| Cloud | AWS: CloudFront, S3, Lambda, RDS, ECR, CloudWatch, SNS, Budgets |
| Infrastructure and CI/CD | Terraform, GitHub Actions, Trivy |
| IDE | Any Maven-aware IDE (NetBeans, IntelliJ, VS Code); none is needed to build it |

## Architecture

On a laptop, Docker Compose runs the same backend image that AWS runs:

```
 Browser
    |  http://localhost:8080
    v
+---------------------------+  frontend/   image ngo-frontend (Nginx)
|  static site: CSS, JS,    |  serves its own files; anything it doesn't
|  fonts, images, about     |  have (JSP pages, form posts) goes to the backend
+---------------------------+
    |  "web" network
    v
+---------------------------+  backend/    image ngo-backend (Tomcat 9, no public port)
|  servlets, JSP views,     |
|  auth filter, sessions    |
+---------------------------+
    |  "data" network (internal: no internet access)
    v
+---------------------------+  postgres:17-alpine (official image, no public port)
|  8 tables, kept in a      |
|  Docker volume            |
+---------------------------+
```

- Only the frontend publishes a port. The browser can't reach the backend or the database directly, and the frontend can't reach the database.
- Every service has a health check, and each one starts only after the service behind it is healthy.
- Nginx and Tomcat run as non-root users. Passwords come from environment variables (`.env`), not from the images.
- Tomcat trusts `X-Forwarded-For` / `X-Forwarded-Proto` from Nginx, so it sees the real client IP and is ready for HTTPS.
- The JSP pages stay in the backend because Tomcat renders them on the server; the frontend owns everything static.

### Running on AWS

```mermaid
flowchart LR
    U[Browser] -->|HTTPS| CF[CloudFront]
    CF -->|CSS, JS, images, static pages| S3[(S3 bucket<br/>private)]
    CF -->|pages and forms<br/>+ secret header| L[Lambda<br/>Tomcat 9 container]
    subgraph VPC [Private network, no internet access]
        L --> DB[(RDS<br/>PostgreSQL 17)]
    end
    ECR[ECR<br/>backend images] -.-> L
    L -.-> CW[CloudWatch<br/>logs and alarms]
    CW -.-> E[Email through SNS]
```

- **Private by default:** the database has no public address and accepts connections only from the backend. The S3 bucket can be read only by CloudFront.
- **One way in:** the backend refuses any request without a secret header that CloudFront adds.
- **Small bill:** no NAT gateway, load balancer or always-on server. The database is nearly all of the cost, about $18 a month without AWS credits.
- **Terraform in three stacks:** `infra/bootstrap` (state bucket, image repository, deploy role), `infra/live` (the site) and `infra/monitoring` (budget and alarms). State is kept in S3 with locking.

### One image for Docker and Lambda

The backend image runs unchanged on AWS Lambda (through the [Lambda Web Adapter](https://github.com/aws/aws-lambda-web-adapter)), and locally under the same rules, so problems show up on the laptop first:

| Lambda rule | How the backend handles it |
|---|---|
| Read-only filesystem, only `/tmp` writable | Tomcat's logs, temp and work folders point into `/tmp`; logs go to the console (CloudWatch on Lambda). Compose runs the backend `read_only` too. |
| Many short-lived copies, no sticky sessions | Logins are stored in PostgreSQL (`tomcat_sessions`) and loaded on every request (Tomcat `PersistentValve`). Tested with 3 backend copies behind Nginx and with a backend restart. |
| Cold starts | All 24 JSPs are precompiled during the image build; Tomcat starts in under a second. |
| Health checks | `/health.txt` answers without creating a session, so checks don't write to the database. |

## Project structure

```
frontend/                 static site, served by Nginx
  Dockerfile
  nginx.conf              static files + proxy to the backend
  public/                 assets/ (CSS, JS, fonts, images), about.html
backend/                  Java web app, served by Tomcat 9
  Dockerfile              Maven build + tests, JSP precompile, then Tomcat (+ Lambda Web Adapter)
  docker/                 Tomcat settings for the container: sessions in PostgreSQL, console logging
  pom.xml
  src/main/java/ngo/      servlets, auth filter, password hashing, DB helper
  src/main/webapp/        JSP pages
    WEB-INF/web.xml       settings: database, staff login, UPI, stories
    WEB-INF/jspf/         shared page parts (head, sidebars, messages)
  src/main/resources/db/migration/   database tables, created and upgraded by Flyway
infra/                    Terraform for AWS
  bootstrap/              state bucket, image repository, GitHub deploy role
  live/                   the site, built from modules/ (network, database, backend, edge)
  monitoring/             budget and alarms
.github/workflows/        pipeline.yml (test and deploy), uptime.yml
database/mysql-legacy/    old MySQL scripts, kept only for migrating old data
backend/src/test/java/    JUnit 5 + Mockito unit tests
tests/smoke-test.sh       end-to-end test against the running stack
tests/scan.sh             Trivy vulnerability scan
scripts/release.sh        build, test, scan and push the images to Docker Hub
scripts/aws-bootstrap.sh  one-time AWS setup
scripts/deploy-aws.sh     deploy to AWS (the pipeline runs this too)
compose.yaml              runs the three services together
.env.example              settings for Docker (copy to .env)
docs/runbook.md           what to do when something breaks
docs/screenshots/
```

## Run it locally

### With Docker, from Docker Hub (fastest)

You only need **Docker Desktop**. The images are already built: [`onkar1817/ngo-frontend`](https://hub.docker.com/r/onkar1817/ngo-frontend) and [`onkar1817/ngo-backend`](https://hub.docker.com/r/onkar1817/ngo-backend).
```bash
git clone https://github.com/onkarghugare08/save-poor-aws-serverless.git
cd save-poor-aws-serverless
docker compose pull
docker compose up -d --no-build
```
Open <http://localhost:8080>. The database is created on the first start.

### With Docker, building it yourself

```bash
cp .env.example .env          # optional: set your own passwords
docker compose up -d --build  # also runs the unit tests
```

| Command | What it does |
|---|---|
| `docker compose logs -f backend` | Show the app's logs |
| `docker compose down` | Stop everything, keep the data |
| `docker compose down -v` | Stop everything and **delete the database** |

### Without Docker

You need **JDK 17 or newer**, **Maven**, **Tomcat 9** and **PostgreSQL 17**.

```bash
createdb -U postgres ngo_system                   # 1. empty database; the app creates the tables
mvn -f backend/pom.xml package                    # 2. build backend/target/ROOT.war
cp -r backend/target/ROOT "$CATALINA_HOME/webapps/ROOT"
cp -r frontend/public/* "$CATALINA_HOME/webapps/ROOT/"   # 3. add the static files
```
Check the database settings in `backend/src/main/webapp/WEB-INF/web.xml` (default: `localhost:5432`, user and password `postgres`), start Tomcat and open <http://localhost:8080>.

### Sign in (local copy)
- **Donor:** click **Start donating** to create an account.
- **Staff:** use the **Staff sign in** link in the footer. The demo account is `admin@gmail.com` with password `1234`. Change it before putting the site anywhere public:
  ```bash
  # Prints a hash for the password you type. Put it in ADMIN_PASSWORD_HASH in .env
  # (or admin.passwordHash in web.xml), then run: docker compose up -d
  docker compose run --rm backend java -cp webapps/ROOT/WEB-INF/classes ngo.Passwords
  ```

## Run it on AWS

> **This costs money:** about $18 a month without AWS credits, nearly all of it for the database. [Delete everything](#delete-everything-from-aws) when you are done.

You need **Docker Desktop** (running), **Terraform 1.10+**, the **AWS CLI** (signed in), the **GitHub CLI** (signed in) and **Python**. Run the commands in **Git Bash** from the repository root, with all changes committed. Once per terminal:

```bash
export AWS_REGION=ap-south-1 AWS_PAGER="" MSYS_NO_PATHCONV=1
aws sts get-caller-identity          # checks the AWS sign-in
```

### Start

```bash
# 1. State bucket, image repository and deploy role
rm -f infra/bootstrap/backend.hcl    # only if everything was deleted before
bash scripts/aws-bootstrap.sh

# 2. The whole site; prints its address at the end
bash scripts/deploy-aws.sh

# 3. Tell GitHub the new address
gh variable set SITE_URL --body "$(terraform -chdir=infra/live output -raw site_url)"

# 4. Budget and alarms. First copy infra/monitoring/terraform.tfvars.example to terraform.tfvars and set your email
bash scripts/build-assistant.sh
terraform -chdir=infra/monitoring init -reconfigure -backend-config=../live/backend.hcl
terraform -chdir=infra/monitoring apply

# 5. Turn automatic deployments and the uptime check on
gh workflow enable pipeline.yml
gh workflow enable uptime.yml
```

Type `yes` when Terraform asks, and confirm the subscription email from AWS to receive alarms. The staff email is in `infra/live/terraform.tfvars` and the password in `infra/live/.staff-password.txt`; neither file is committed.

### Delete everything from AWS

> **This can't be undone.** The database and its backups are deleted, and no final snapshot is kept.

Delete in this order, and go on only when the step before has finished without errors. The state bucket goes last, because Terraform needs it to know what to delete.

```bash
# 1. Stop automatic deployments and the uptime check
gh workflow disable pipeline.yml
gh workflow disable uptime.yml

# 2. Budget and alarms
terraform -chdir=infra/monitoring destroy

# 3. The site and the database (can take 30 minutes or more)
terraform -chdir=infra/live destroy -var image_tag=none

# 4. Image repository and deploy role. The state bucket is protected, so Terraform lets go of it first
BUCKET=$(terraform -chdir=infra/bootstrap output -raw state_bucket)
terraform -chdir=infra/bootstrap state rm aws_s3_bucket.state
terraform -chdir=infra/bootstrap destroy

# 5. Empty the state bucket, including old versions, and delete it
aws s3api list-object-versions --bucket "$BUCKET" --output text \
    --query '[Versions,DeleteMarkers][].[Key,VersionId]' | tr -d '\r' |
while read -r KEY VERSION; do
    aws s3api delete-object --bucket "$BUCKET" --key "$KEY" --version-id "$VERSION" </dev/null
done
aws s3 rb "s3://$BUCKET"
rm -f infra/bootstrap/backend.hcl infra/live/backend.hcl
```

Check that nothing is left; each command should print nothing:

```bash
aws rds describe-db-instances --query 'DBInstances[].DBInstanceIdentifier' --output text
aws lambda list-functions --query "Functions[?starts_with(FunctionName, 'ngo-')].FunctionName" --output text
aws s3api list-buckets --query "Buckets[?starts_with(Name, 'ngo-')].Name" --output text
```

## Tests and security scan

| What | How | Covers |
|---|---|---|
| Unit tests (39) | Run on every backend image build; a failure stops the build. Without Docker: `mvn -f backend/pom.xml test` | Password hashing, CSRF tokens, sessions and roles, the access rules in `AuthFilter`, settings from environment variables, YouTube link parsing |
| Smoke test (18 checks) | `bash tests/smoke-test.sh` with the stack running | Static files from the frontend, pages through the proxy, sign-in redirects, CSRF refusal, register and sign in as a donor, network isolation |
| Vulnerability scan | `docker compose build && bash tests/scan.sh` | OS packages, Java libraries, secrets and Dockerfile mistakes, using [Trivy](https://trivy.dev) |

Last scan: **no HIGH or CRITICAL findings** in `ngo-frontend`, `ngo-backend`, the Java dependencies or the Dockerfiles. Both images apply OS security updates when they're built. The official `postgres:17-alpine` image is reported separately: its findings are in `gosu` (used only at container start to drop root) and BusyBox `wget` (not used), and they clear when the image is updated upstream.

## CI/CD pipeline

Every push to `main` is tested and, if everything passes, deployed to AWS by GitHub Actions. Pull requests run the same tests but never deploy.

```mermaid
flowchart LR
    P[git push] --> A[Build images<br/>unit tests, smoke test, Trivy]
    P --> B[Terraform checks<br/>fmt, validate, static paths]
    A --> D[Deploy<br/>scripts/deploy-aws.sh]
    B --> D
    D --> E[Smoke test<br/>on the live site]
```

A real run, from push to live in about 5 minutes ([see all runs](https://github.com/onkarghugare08/save-poor-aws-serverless/actions/workflows/pipeline.yml)):

![Pipeline run on GitHub Actions: build, test and scan on two CPU types, Terraform checks, then deploy to AWS](docs/screenshots/pipeline.png)

- **No AWS keys in GitHub.** The deploy job exchanges a short-lived GitHub token for temporary AWS credentials (OIDC). Only workflows on `main` of this repository can do that.
- **Limited deploy role.** It can ship the backend, the static files and CloudFront changes. IAM, the network and the database are read-only to it, so changes to those are applied by hand with `bash scripts/deploy-aws.sh`.
- **Rolling back:** `git revert <commit>` and push.

### Monitoring

- **Budget and alarms** (`infra/monitoring`, Terraform): emails for a $20 monthly budget, backend errors, throttling, and database outage, CPU and storage. The [runbook](docs/runbook.md) says what to do for each one. It is applied by hand, so the pipeline can't switch off its own alarms.
- **Incident assistant** (`assistant/`): when an alarm fires, a read-only Lambda function emails the error logs, metrics, database status, recent deploys and the runbook's advice, with secrets and personal data removed. Claude can write the report instead: see [Where AI is used](#where-ai-is-used).
- **Uptime check** (`.github/workflows/uptime.yml`): opens the live site from outside AWS every 15 minutes.

All six alarms OK in CloudWatch:

![CloudWatch overview: 6 alarms OK, none in alarm](docs/screenshots/alarms.png)

The two emails from a test alarm:

| CloudWatch alarm | Incident assistant's report |
|---|---|
| ![Alarm email for a test of ngo-prod-backend-errors](docs/screenshots/alarm-email.png) | ![Incident report email with runbook advice, logs and metrics](docs/screenshots/incident-report-email.png) |

### Where AI is used

AI has one optional job here: helping the person who runs the site understand an incident. Donors and NGO staff never use it, and the website works fully without it.

```mermaid
flowchart LR
    A[CloudWatch alarm] --> B[Assistant Lambda<br/>collects the evidence]
    B --> C[Secrets and personal<br/>data removed]
    C -->|AI off, the default| D[Email: evidence and<br/>runbook advice]
    C -->|AI on| E[Claude] --> F[Email: likely cause<br/>and next steps]
```

- **Off by default:** each AI report costs money, so `assistant_provider` is `"none"`. The AI mode is built, but so far only the free mode has been used on AWS.
- **It only advises:** the assistant reads logs, metrics and status and sends an email. It can't change the site, and each AI report says to check it before acting on it.
- **Safe input:** the log text is marked as data, and Claude is told never to follow instructions found in it.
- **Limited cost:** at most 10 reports a day.
- **Works if AI fails:** if Claude can't be reached, the normal evidence email is sent instead.

To turn it on, see [the incident report](docs/runbook.md#the-incident-report) in the runbook.

## Releasing the Docker Hub images

The pipeline deploys to AWS. The public Docker Hub images are released by hand:

```mermaid
flowchart LR
    A[Write code<br/>backend/ frontend/] --> B[Unit tests<br/>JUnit + Mockito]
    B --> C[Build images<br/>docker compose build]
    C --> D[Run the stack<br/>docker compose up]
    D --> E[Smoke test<br/>tests/smoke-test.sh]
    E --> F[Security scan<br/>tests/scan.sh - Trivy]
    F --> G[Push to Docker Hub<br/>:commit + :latest]
    G --> I[Anyone runs it<br/>docker compose pull + up]
```

| Step | Command | What happens |
|---|---|---|
| 1. Code | edit `backend/` or `frontend/` | Java and JSP go in the backend; CSS, JS, images and static pages in the frontend |
| 2. Unit tests | `docker compose build backend` | Maven runs 39 tests inside the build; a failure stops it |
| 3. Build | `docker compose build` | Makes `onkar1817/ngo-frontend` and `onkar1817/ngo-backend` |
| 4. Run | `docker compose up -d` | Starts frontend, backend and `postgres:17-alpine`, each after the one behind it is healthy |
| 5. Smoke test | `bash tests/smoke-test.sh` | 18 end-to-end checks through the real stack |
| 6. Scan | `bash tests/scan.sh` | Trivy fails on any HIGH or CRITICAL finding in our images or code |
| 7. Release | `bash scripts/release.sh` | Runs steps 3 to 6, then pushes both images to Docker Hub as `:<git commit>` and `:latest` |
| 8. Run | `docker compose pull && docker compose up -d --no-build` | Any machine with Docker runs the released images |

**Rolling back:** every release is also tagged with its git commit, so an older version runs with `TAG=<commit> docker compose up -d --no-build`.

**Releasing** needs `docker login` once. These images are for `linux/amd64` (Intel and AMD machines); the pipeline builds the ARM image that Lambda uses.

## Settings (`web.xml`)

With Docker, set these in `.env` instead: each setting has an environment variable that overrides it (`db.password` -> `DB_PASSWORD`, `admin.passwordHash` -> `ADMIN_PASSWORD_HASH`, `ngo.upiId` -> `NGO_UPI_ID`).

| Setting | What it does |
|---|---|
| `db.url`, `db.user`, `db.password` | PostgreSQL connection |
| `admin.email`, `admin.passwordHash` | Staff sign-in. The password is stored only as a hash. |
| `ngo.upiId` | The NGO's UPI ID. Empty means no real payment link is shown. |
| `ngo.paymentDemo` | `true` simulates the UPI payment step while `ngo.upiId` is empty |
| `ngo.stories` | YouTube videos for the home page, one per line: `https://youtu.be/ID \| Title` |

## What I'd build next

- Integration tests for each servlet against a throwaway PostgreSQL (Testcontainers)
- A JSON API in the backend, so the frontend could become a standalone single-page app
- A real payment gateway in place of demo mode

## Author

Built by **Onkar Ghugare** as a Java web development project. GitHub: [@onkarghugare08](https://github.com/onkarghugare08)
